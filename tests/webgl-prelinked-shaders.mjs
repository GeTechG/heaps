// Run from the checkout with Node, Playwright with Chromium, and Terser installed.
// PLAYWRIGHT_MODULE, TERSER_MODULE, CHROMIUM, and HL can point to packages or binaries outside the checkout.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { brotliCompressSync } from 'node:zlib';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT_MODULE ?? 'playwright');
const { minify } = require(process.env.TERSER_MODULE ?? 'terser');
const tmp = mkdtempSync(join(tmpdir(), 'heaps-webgl-prelinked-'));
const env = { ...process.env, PATH: `${process.cwd()}/tools:${process.env.PATH}`, HAXE_STD_PATH: '.haxe/std' };
const common = ['-lib', 'heaps', '-cp', 'tests', '-D', 'heaps_emit_tile_buffering'];
const fixture = 'WebGLPrelinkedShaderTest';

function haxe(...args) {
	execFileSync('.haxe/haxe', [...common, ...args], { env, timeout: 45_000, stdio: 'inherit' });
}

function resolveHl() {
	if (process.env.HL) return process.env.HL;
	try {
		execFileSync('hl', ['--version'], { stdio: 'ignore', timeout: 5_000 });
		return 'hl';
	} catch {
		return null;
	}
}

function verifyHashLinkGating() {
	const minSource = join(tmp, 'MinHl.hx');
	const minOut = join(tmp, 'min.hl');
	writeFileSync(minSource, [
		'class MinHl extends hxd.App {',
		'\toverride function init() {',
		'\t\tnew h2d.Bitmap(h2d.Tile.fromColor(0xFFFFFF, 8, 8), s2d);',
		'\t}',
		'\tstatic function main() new MinHl();',
		'}',
	].join('\n'));
	execFileSync('.haxe/haxe', ['-lib', 'heaps', '-lib', 'hlsdl', '-cp', tmp, '-main', 'MinHl', '-hl', minOut],
		{ env, timeout: 45_000, stdio: 'inherit' });
	const bytecode = readFileSync(minOut);
	const ascii = bytecode.toString('latin1');
	const utf16 = bytecode.toString('utf16le');
	for (const forbidden of [
		'Sha256', 'getWebKey', 'webSource', 'webKey', 'prelinkable source identity',
		'encodeOutput', 'glInputNames', 'compileShaderStack', 'WebShaderLibrary',
	]) {
		assert.equal(ascii.includes(forbidden) || utf16.includes(forbidden), false,
			`Ordinary HL build must not retain ${forbidden}`);
	}
	// HashLink offline bakers opt in via -D heaps_webgl_prelinked.
	const baker = join(tmp, 'baker.hl');
	haxe('-main', fixture, '-D', 'heaps_webgl_prelinked', '-hl', baker);
	const hlBin = resolveHl();
	console.log(JSON.stringify({ hashlinkPlainBytes: bytecode.length, hlRuntime: hlBin !== null }));
	return { baker, hlBin };
}

function size(bytes) {
	return { raw: Buffer.byteLength(bytes), brotli: brotliCompressSync(bytes).length };
}

async function build(strict) {
	const name = strict ? 'strict' : 'dynamic';
	const script = join(tmp, `${name}.js`);
	haxe('-main', fixture, '-dce', 'full', '-D', 'analyzer-optimize', '-D', 'source-map',
		...(strict ? ['-D', 'heaps_webgl_prelinked'] : []), '-js', script);
	const sm = readFileSync(`${script}.map`, 'utf8');
	const result = await minify({ [`${name}.js`]: readFileSync(script, 'utf8') }, { sourceMap: { content: sm } });
	const sources = JSON.parse(result.map).sources;
	for (const name of ['Eval', 'Linker', 'Splitter', 'Dce', 'GlslOut']) {
		const present = sources.some(source => source.endsWith(`/hxsl/${name}.hx`));
		assert.equal(present, !strict, `${name} source attribution in ${script}`);
	}
	writeFileSync(script, result.code);
	return { file: `${name}.js`, ...size(result.code) };
}

function instrument(fragmentLod) {
	const getContext = HTMLCanvasElement.prototype.getContext;
	const installed = new WeakSet();
	window.fixturePrograms = [];
	window.fixtureLodExtensionQueries = 0;
	HTMLCanvasElement.prototype.getContext = function (...args) {
		const gl = getContext.apply(this, args);
		if (!gl || !['webgl', 'webgl2', 'experimental-webgl'].includes(args[0]) || installed.has(gl)) return gl;
		installed.add(gl);
		const es100 = args[0] !== 'webgl2';
		const debug = gl.getExtension('WEBGL_debug_renderer_info');
		window.fixtureGpu = gl.getParameter(debug ? debug.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
		const programs = new WeakMap();
		const shaders = new WeakMap();
		let current;
		function hook(name, callback) {
			const original = gl[name].bind(gl);
			gl[name] = (...args) => callback(original, args);
		}
		function measure(run, args) {
			const start = performance.now();
			const value = run(...args);
			return { value, ms: performance.now() - start };
		}
		hook('getExtension', (run, args) => {
			if (args[0].toLowerCase() !== 'ext_shader_texture_lod') return run(...args);
			window.fixtureLodExtensionQueries++;
			if (!fragmentLod) return null;
			const extension = run(...args);
			if (!extension) throw new Error('This browser run requires EXT_shader_texture_lod');
			return extension;
		});
		hook('shaderSource', (run, [shader, source]) => {
			if ((source.includes('gl_Position') || !es100 || !fragmentLod) &&
				/#extension\s+GL_EXT_shader_texture_lod\b/.test(source))
				throw new Error('Unexpected fragment LOD extension in submitted GLSL');
			if (source.includes('vertexTint_varying') && source.includes('gl_Position')) {
				const explicitLod = es100
					? /\btexture2DLod\s*\(/.test(source) && /\btextureCubeLod\s*\(/.test(source)
					: [...source.matchAll(/\btextureLod\s*\(/g)].length === 2;
				if (!explicitLod) throw new Error('The vertex LOD fixture must sample both textures at explicit LOD');
				window.fixtureVertexLodChecked = true;
			}
			return run(shader, source);
		});
		hook('compileShader', (run, args) => {
			const { value, ms } = measure(run, args);
			shaders.set(args[0], { compileMs: ms });
			return value;
		});
		hook('getShaderParameter', (run, args) => {
			if (args[1] !== gl.COMPILE_STATUS) return run(...args);
			const { value, ms } = measure(run, args);
			shaders.get(args[0]).statusMs = ms;
			return value;
		});
		hook('createProgram', (run, args) => {
			const program = run(...args);
			const record = { phase: window.fixturePhase, stages: [] };
			programs.set(program, record);
			window.fixturePrograms.push(record);
			return program;
		});
		hook('attachShader', (run, args) => {
			programs.get(args[0]).stages.push(shaders.get(args[1]));
			return run(...args);
		});
		hook('linkProgram', (run, args) => {
			const { value, ms } = measure(run, args);
			programs.get(args[0]).linkMs = ms;
			return value;
		});
		hook('getProgramParameter', (run, args) => {
			if (args[1] !== gl.LINK_STATUS) return run(...args);
			const { value, ms } = measure(run, args);
			programs.get(args[0]).linkStatusMs = ms;
			return value;
		});
		hook('useProgram', (run, args) => {
			current = programs.get(args[0]);
			if (!current || current.firstUseMs !== undefined) return run(...args);
			const { value, ms } = measure(run, args);
			current.firstUseMs = ms;
			return value;
		});
		for (const name of ['drawArrays', 'drawElements']) {
			hook(name, (run, args) => {
				if (!current || current.firstDrawMs !== undefined) return run(...args);
				const { value, ms } = measure(run, args);
				current.firstDrawMs = ms;
				return value;
			});
		}
		return gl;
	};
}

async function run(arm, script, profile, data, fragmentLod = true) {
	const pageFile = join(tmp, 'fixture.html');
	const preload = data ? `<script>globalThis.fixtureLibrary = ${JSON.stringify(data)};</script>` : '';
	writeFileSync(pageFile, `<!doctype html><meta charset="utf-8">
		<style>body{margin:0} canvas{width:128px;height:72px;display:block}</style>
		<canvas id="webgl"></canvas>${preload}<script defer src="${script}"></script>`);
	const browser = await chromium.launch({
		executablePath: process.env.CHROMIUM,
		args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
		timeout: 10_000,
	});
	try {
		const page = await browser.newPage({ viewport: { width: 800, height: 600 }, deviceScaleFactor: 1 });
		await page.bringToFront();
		await page.addInitScript(instrument, fragmentLod);
		const url = pathToFileURL(pageFile);
		url.searchParams.set('profile', profile);
		if (fragmentLod) url.searchParams.set('mipCopy', '1');
		if (arm === 'prepared') url.searchParams.set('warm', '1');
		if (arm === 'priority-change') url.searchParams.set('priorityChange', '1');
		if (arm === 'retry-miss') url.searchParams.set('retryMiss', '1');
		const result = await Promise.race([
			new Promise((_, reject) => page.once('pageerror', reject)),
			(async () => {
				await page.goto(url.href, { timeout: 10_000 });
				if (arm === 'retry-miss') {
					await page.waitForFunction(() => window.fixtureRetryPassed, null, { timeout: 10_000 });
					return null;
				}
				await page.waitForFunction(() => window.fixtureResult, null, { timeout: 12_000 });
				return await page.evaluate(() => ({
					...window.fixtureResult, programs: window.fixturePrograms, gpu: window.fixtureGpu,
					vertexLodChecked: window.fixtureVertexLodChecked,
					lodExtensionQueries: window.fixtureLodExtensionQueries,
				}));
			})(),
		]);
		if (arm === 'retry-miss') return;
		assert.equal(result.profile, profile, `${arm} WebGL profile`);
		assert.equal(result.vertexLodChecked, true, `${arm} submitted the vertex LOD shader`);
		assert.equal(result.lodExtensionQueries, profile === 100 ? 2 : 0, `${arm} initial and restored context extension queries`);
		console.log(JSON.stringify({ arm, fragmentLod, chromium: browser.version(), ...result }));
		return result;
	} finally {
		await browser.close();
	}
}

try {
	const hlBaker = verifyHashLinkGating();
	const dynamic = await build(false);
	const strict = await build(true);
	for (const [profile, fragmentLod] of [[100, false], [100, true], [300, true]]) {
		const output = join(tmp, `shaders-${profile}.json`);
		const reverse = join(tmp, 'reverse.json');
		const bakeArgs = [String(profile), ...(fragmentLod ? ['mip-copy'] : [])];
		haxe('--run', fixture, output, ...bakeArgs);
		haxe('--run', fixture, reverse, ...bakeArgs, 'reverse');
		const data = readFileSync(output, 'utf8');
		assert.equal(data, readFileSync(reverse, 'utf8'), `deterministic ES ${profile} bundle`);
		if (hlBaker.hlBin) {
			const hlOut = join(tmp, `hl-shaders-${profile}.json`);
			const hlReverse = join(tmp, 'hl-reverse.json');
			execFileSync(hlBaker.hlBin, [hlBaker.baker, hlOut, ...bakeArgs], { env, timeout: 45_000, stdio: 'inherit' });
			execFileSync(hlBaker.hlBin, [hlBaker.baker, hlReverse, ...bakeArgs, 'reverse'], { env, timeout: 45_000, stdio: 'inherit' });
			const hlData = readFileSync(hlOut, 'utf8');
			assert.equal(hlData, readFileSync(hlReverse, 'utf8'), `deterministic HL ES ${profile} bundle`);
			assert.deepStrictEqual(JSON.parse(hlData), JSON.parse(data), `HL ES ${profile} bundle matches eval`);
		}
		const library = size(data);
		console.log(JSON.stringify({
			profile, fragmentLod, dynamic, strict, library,
			strictTotal: { raw: strict.raw + library.raw, brotli: strict.brotli + library.brotli },
		}));
		const baseline = await run('dynamic', dynamic.file, profile, null, fragmentLod);
		const cold = await run('cold', strict.file, profile, data, fragmentLod);
		const prepared = await run('prepared', strict.file, profile, data, fragmentLod);
		for (const variant of [cold, prepared]) {
			for (const field of ['hashes', 'colors', 'drawCalls', 'switches'])
				assert.deepEqual(variant[field], baseline[field], `ES ${profile} ${field}`);
		}
		const at = (r, phase) => r.programs.filter(p => p.phase === phase).length;
		assert.ok(at(cold, 'first') > 0 && at(cold, 'restored') === at(cold, 'first'), 'cold program rebuild');
		assert.equal(at(cold, 'first'), at(baseline, 'first'), 'program sharing during draws');
		assert.equal(at(prepared, 'first') + at(prepared, 'steady') + at(prepared, 'restored'), 0);
		assert.equal(at(prepared, 'prepare'), prepared.prepared);
		assert.equal(at(prepared, 'recoveryPrepare'), prepared.prepared);
		if (profile === 300) {
			await assert.rejects(run('priority-change', strict.file, profile, data),
				/Undeclared WebGL shader variant.*FixtureMaterial.*77/);
			await run('retry-miss', strict.file, profile, data);
		}
	}
} finally {
	rmSync(tmp, { recursive: true, force: true });
}
