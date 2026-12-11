// Run with the pinned compiler and node tests/webgl-prelinked-shaders.mjs.
// Standalone bake: haxe -lib heaps -cp tests -D heaps_emit_tile_buffering --run WebGLPrelinkedShaderTest /tmp/web-shaders.json 100
import h3d.pass.Copy;
import hxsl.WebShaderLibrary;
import hxsl.ShaderList;
#if js
import js.html.webgl.RenderingContext as GL;
#end

private class FixtureMaterial extends hxsl.Shader {
	static var SRC = {
		var pixelColor : Vec4;
		var calculatedUV : Vec2;
		@global var fixtureWeight : Float;
		@param var gain : Float;
		@param var overlay : Sampler2D;
		@const var invert : Bool;
		function fragment() {
			var layer = overlay.get(calculatedUV).rgb;
			if( invert ) layer = vec3(1) - layer;
			pixelColor.rgb = pixelColor.rgb * gain + layer * fixtureWeight;
		}
	};
}

private class FixtureVertexLod extends hxsl.Shader {
	static var SRC = {
		var input : { uv : Vec2 };
		var pixelColor : Vec4;
		var vertexTint : Vec3;
		@param var image : Sampler2D;
		@param var cube : SamplerCube;
		function vertex() {
			vertexTint = image.getLod(input.uv, 0.0).rgb + cube.getLod(vec3(1, 0, 0), 0.0).rgb;
		}
		function fragment() {
			pixelColor.rgb *= vertexTint;
		}
	};
}

#if (eval || (sys && heaps_webgl_prelinked))
private class FixtureFragmentLod extends hxsl.Shader {
	static var SRC = {
		var pixelColor : Vec4;
		var calculatedUV : Vec2;
		@param var image : Sampler2D;
		@param var cube : SamplerCube;
		function fragment() {
			pixelColor.rgb *= image.getLod(calculatedUV, 0.0).rgb + cube.getLod(vec3(1, 0, 0), 0.0).rgb;
		}
	};
}
#end

private class FixtureAlias extends hxsl.Shader {
	static var SRC = {
		var pixelColor : Vec4;
		var calculatedUV : Vec2;
		@global var fixtureWeight : Float;
		@param var unused : Float;
		@param var gain : Float;
		@param var overlay : Sampler2D;
		@const var invert : Bool;
		function fragment() {
			var layer = overlay.get(calculatedUV).rgb;
			if( invert ) layer = vec3(1) - layer;
			pixelColor.rgb = pixelColor.rgb * gain + layer * fixtureWeight;
		}
	};
}

private class FixtureTint extends hxsl.Shader {
	static var SRC = {
		var pixelColor : Vec4;
		@param var blue : Float;
		function fragment() {
			pixelColor.b *= blue;
		}
	};
}

private class FixtureUndeclared extends hxsl.Shader {
	static var SRC = {
		var pixelColor : Vec4;
		function fragment() {
			pixelColor.rgb = pixelColor.bgr;
		}
	};
}

#if (js && heaps_webgl_prelinked)
private class RetryBitmap extends h2d.Bitmap {
	override function draw( ctx : h2d.RenderContext ) {
		for( _ in 0...2 ) {
			var reason = "";
			try super.draw(ctx) catch( e : Dynamic ) reason = Std.string(e);
			if( reason.indexOf("Undeclared WebGL shader variant") < 0 || reason.indexOf("FixtureAlias") < 0 )
				throw "Expected a fresh shader miss on each attempt: " + reason;
		}
		js.Syntax.code("globalThis.fixtureRetryPassed = true");
	}
}
#end

class WebGLPrelinkedShaderTest #if js extends hxd.App2D #end {
	static function check( condition : Bool, message : String ) {
		if( !condition ) throw message;
	}

	static function materialStack( shader : hxsl.Shader ) {
		shader.setPriority(2);
		var tint = new FixtureTint();
		tint.blue = 0.5;
		var stack = ShaderList.addSort(shader, null);
		return ShaderList.addSort(tint, stack);
	}

	static function tileStack( shader : hxsl.Shader ) {
		var base = new h3d.shader.Base2d();
		base.setPriority(100);
		#if !heaps_emit_tile_buffering
		base.isRelative = base.hasUVPos = true;
		#end
		return new ShaderList(base, materialStack(shader));
	}

	static function constantOutput() : Array<hxsl.Output> {
		return [Vec4([Const(0.000001), Const(0.125), Const(0.25), Const(1.0)])];
	}

	#if (eval || (sys && heaps_webgl_prelinked))
	static function bake( profile : WebShaderProfile, reverse : Bool, mipCopy : Bool ) {
		if( reverse ) hxsl.Globals.allocID("preexisting.export.global");
		var builder = new WebShaderLibraryBuilder();
		var globals = new hxsl.Globals();
		var filter = new h3d.pass.ColorMatrix.ColorMatrixShader();
		filter.useAlpha = true;
		var particles = new h2d.Particles();
		var a = new FixtureMaterial();
		a.gain = reverse ? 0.9 : 0.2;
		var b = new FixtureAlias();
		b.gain = reverse ? 0.1 : 0.4;
		var special = new FixtureMaterial();
		special.invert = true;
		var relative = #if heaps_emit_tile_buffering false #else true #end;
		var entries : Array<() -> Void> = [
			() -> builder.add2D(profile, globals, null),
			() -> builder.add2D(profile, globals, null, true, true),
			() -> builder.add2D(profile, globals, null, true),
			() -> builder.add(profile, globals, tileStack(a)),
			() -> builder.add(profile, globals, tileStack(b)),
			() -> builder.add(profile, globals, tileStack(special)),
			() -> builder.add2D(profile, globals, new ShaderList(new FixtureVertexLod()), relative, relative),
			() -> builder.add(profile, globals, tileStack(a), constantOutput()),
			() -> builder.add2D(profile, globals, @:privateAccess particles.shaders, true),
			() -> builder.add(profile, globals, new ShaderList(filter)),
			() -> builder.add(profile, globals, new ShaderList(new Copy().shader)),
		];
		if( mipCopy ) {
			var copy = new Copy();
			copy.shader.explicitLod = true;
			entries.push(() -> builder.add(profile, globals, new ShaderList(copy.shader)));
		}
		if( reverse ) entries.reverse();
		for( add in entries ) add();
		a.gain = 0.6;
		builder.add(profile, globals, tileStack(a));
		var payload = builder.save();

		var library = WebShaderLibrary.load(payload);
		var damaged = haxe.Json.parse(payload);
		var variant = damaged.variants[0];
		var index : Int = variant.program;
		variant.program = (index + 1) % damaged.programs.length;
		var error = "";
		try WebShaderLibrary.load(haxe.Json.stringify(damaged)) catch( e : Dynamic ) error = Std.string(e);
		check(error.indexOf("Invalid WebGL shader library variant") >= 0, "A swapped program index was accepted");
		function resolve( shader : hxsl.Shader ) {
			var stack = new ShaderList(hxsl.Cache.get().getLinkShader([Value("output.color")]), tileStack(shader));
			for( s in stack.next ) s.updateConstants(globals);
			return library.resolve(profile, stack, Default);
		}
		var original = resolve(a);
		var alias = resolve(b);
		var inverted = resolve(special);
		check(original.id == alias.id && original.id != inverted.id, "Program sharing or specialization was lost");
		check(haxe.Json.parse(payload).variants.length == entries.length, "A uniform value created another variant");
		check(original.fragment.globals.path == "fixtureWeight"
			&& original.fragment.globals.gid == hxsl.Globals.allocID("fixtureWeight"), "Global binding did not rebase");
		function gainIndex( p : hxsl.RuntimeShader.AllocParam ) {
			while( p != null && p.name != "gain" ) p = p.next;
			check(p != null, "Missing gain binding");
			return p.index;
		}
		check(gainIndex(original.fragment.params) != gainIndex(alias.fragment.params), "Fixture did not vary parameter mappings");
		check(original.fragment.textures.next != null && original.fragment.texturesCount == 2, "Sampler metadata was lost");
		for( v in original.vertex.data.vars )
			check(original.vertex.glInputNames.get(v.id) != null, "Missing GLSL input name " + v.name);
		return payload;
	}

	static function verifyKeys( profile : WebShaderProfile ) {
		var globals = new hxsl.Globals();
		var a = new FixtureMaterial();
		var stack = tileStack(a);
		var base : h3d.shader.Base2d = cast stack.s;
		var aNode = stack.next;
		var bNode = aNode.next;
		var out = hxsl.Cache.get();
		var defaultOutput = out.getLinkShader([Value("output.color")]);
		var keys = new Map<String,Bool>();
		function distinct( expectedProfile, shaders, output ) {
			var list = new ShaderList(output, shaders);
			for( s in shaders ) s.updateConstants(globals);
			var key = @:privateAccess WebShaderLibrary.makeKey(expectedProfile, list, Default);
			check(!keys.exists(key), "Variant identity collided " + key);
			keys.set(key, true);
		}
		distinct(profile, stack, defaultOutput);
		distinct(profile == ES100 ? ES300 : ES100, stack, defaultOutput);
		distinct(profile, new ShaderList(base, new ShaderList(bNode.s, new ShaderList(aNode.s))), defaultOutput);
		a.setPriority(9);
		distinct(profile, stack, defaultOutput);
		a.setPriority(2);
		a.invert = true;
		distinct(profile, stack, defaultOutput);
		a.invert = false;
		base.killAlpha = true;
		distinct(profile, stack, defaultOutput);
		base.killAlpha = false;
		distinct(profile, stack, out.getLinkShader([Value("output.color")], "other.position"));
		distinct(profile, stack, out.getLinkShader([Value("other.color")]));
		@:privateAccess a.shader.webKey = "new-source-with-same-name";
		distinct(profile, stack, defaultOutput);
	}

	static function verifyFragmentLod( profile : WebShaderProfile ) {
		var builder = new WebShaderLibraryBuilder();
		builder.add2D(profile, new hxsl.Globals(), new ShaderList(new FixtureFragmentLod()));
		var source : String = haxe.Json.parse(builder.save()).programs[0].fragment;
		var extension = "#extension GL_EXT_shader_texture_lod : enable";
		if( profile == ES100 ) {
			check(source.indexOf(extension) >= 0 && source.indexOf("texture2DLodEXT(") >= 0 && source.indexOf("textureCubeLodEXT(") >= 0,
				"ES 100 fragment LOD must use the extension builtins");
		} else {
			check(source.indexOf(extension) < 0 && source.split("textureLod(").length == 3,
				"ES 300 fragment LOD must use core textureLod for both samplers");
		}
	}

	static function main() {
		var args = Sys.args();
		var profile = switch( args[1] ) {
		case "100": ES100;
		case "300": ES300;
		default: throw "Pass the output path and profile (100 or 300)";
		};
		sys.io.File.saveContent(args[0], bake(profile, args.contains("reverse"), args.contains("mip-copy")));
		verifyKeys(profile);
		verifyFragmentLod(profile);
	}
	#elseif js
	var driver : h3d.impl.GlDriver;
	var material : FixtureMaterial;
	var alias : FixtureAlias;
	var frames = 0;
	var recovery = false;
	var recovered = false;
	var warm = false;
	var canvas : js.html.CanvasElement;
	var hashes : Array<String> = [];
	var colors : Array<Array<Int>> = [];
	var drawCalls : Array<Int> = [];
	var switches : Array<Int> = [];
	var intervals : Array<Float> = [];
	var firstFrameMs : Float;
	var previous : Float;
	var prepareMs = 0.;
	var prepared = 0;
	var recoveryPrepared = 0;

	override function init() {
		canvas = cast js.Browser.document.getElementById("webgl");
		driver = cast engine.driver;
		driver.gl.getExtension("WEBGL_lose_context");
		warm = js.Browser.location.search.indexOf("warm=1") >= 0;
		engine.backgroundColor = 0;
		s2d.renderer.globals.set("fixtureWeight", 0.5);
		#if heaps_webgl_prelinked
		driver.webShaderLibrary = WebShaderLibrary.load(js.Syntax.code("globalThis.fixtureLibrary"));
		#end

		var tile = h2d.Tile.fromColor(0xFFFFFF, 24, 24);
		var left = new h2d.Bitmap(tile, s2d);
		left.setPosition(4, 4);
		material = new FixtureMaterial();
		material.overlay = h3d.mat.Texture.fromColor(0xFF0000);
		attach(left, material);

		#if heaps_webgl_prelinked
		var retryMiss = js.Browser.location.search.indexOf("retryMiss=1") >= 0;
		var right = retryMiss ? new RetryBitmap(tile, s2d) : new h2d.Bitmap(tile, s2d);
		#else
		var right = new h2d.Bitmap(tile, s2d);
		#end
		right.setPosition(36, 4);
		alias = new FixtureAlias();
		alias.overlay = h3d.mat.Texture.fromColor(0x00FF00);
		#if heaps_webgl_prelinked
		alias.invert = retryMiss;
		if( js.Browser.location.search.indexOf("priorityChange=1") >= 0 ) {
			attach(right, material);
			s2d.renderer.onBeginDraw = obj -> {
				if( obj == right ) material.setPriority(77);
				return true;
			};
		} else
		#end
			attach(right, alias);

		var specialized = new h2d.Bitmap(tile, s2d);
		specialized.setPosition(68, 4);
		var special = new FixtureMaterial();
		special.gain = 0.25;
		special.overlay = material.overlay;
		special.invert = true;
		attach(specialized, special);

		var lod = new FixtureVertexLod();
		lod.image = material.overlay;
		lod.cube = new h3d.mat.Texture(1, 1, [Cube]);
		lod.cube.realloc = () -> lod.cube.clear(0x0000FF);
		lod.cube.realloc();
		var lodBitmap = new h2d.Bitmap(tile, s2d);
		lodBitmap.setPosition(100, 4);
		lodBitmap.addShader(lod);

		var filtered = new h2d.Bitmap(h2d.Tile.fromColor(0xFF0000, 24, 24), s2d);
		filtered.setPosition(4, 36);
		filtered.filter = h2d.filter.ColorMatrix.grayed();

		var batch = new h2d.SpriteBatch(h2d.Tile.fromColor(0x0000FF, 8, 8), s2d);
		batch.setPosition(36, 36);
		for( i in 0...4 ) {
			var item = batch.alloc(batch.tile);
			item.x = (i % 2) * 8;
			item.y = (i >> 1) * 8;
		}

		var particles = new h2d.Particles(s2d);
		particles.setPosition(80, 48);
		var group = particles.addGroup();
		group.texture = h3d.mat.Texture.fromColor(0xFFFF00);
		group.size = 12;
		group.nparts = 2;
		group.speed = group.emitDist = 0;
		// Programmatic groups need the gravity direction initialized on JS.
		group.gravityAngle = 0;
		group.emitSync = 1;
		group.life = 10;
		group.isRelative = true;
		group.fadeIn = 0;
		group.rebuild();
		#if heaps_webgl_prelinked
		if( warm ) {
			phase("prepare");
			var start = now();
			prepared = driver.prepareWebShaders();
			prepareMs = now() - start;
			check(prepared > 0 && driver.prepareWebShaders() == 0, "Preparation must reuse existing programs");
		}
		#end
	}

	function attach( obj : h2d.Drawable, shader : hxsl.Shader ) {
		for( s in materialStack(shader) ) obj.addShader(s);
	}

	function exerciseMiss() {
		var output = new h3d.pass.OutputShader();
		var globals = new hxsl.Globals();
		var stack = new ShaderList(new h3d.shader.ScreenShader(), new ShaderList(new FixtureUndeclared()));
		#if heaps_webgl_prelinked
		function expectMiss( requested, name ) {
			var reason = "";
			try output.compileShaders(globals, requested) catch( e : Dynamic ) reason = Std.string(e);
			check(reason.indexOf("Undeclared WebGL shader variant") >= 0 && reason.indexOf(name) >= 0,
				"Missing or stale variant did not identify the requested shader: " + reason);
		}
		expectMiss(stack, "FixtureUndeclared");
		var stale = new FixtureMaterial();
		var originalKey = @:privateAccess stale.shader.webKey;
		@:privateAccess stale.shader.webKey = "outdated-fixture-source";
		expectMiss(tileStack(stale), "outdated-fixture-source");
		@:privateAccess stale.shader.webKey = originalKey;
		output.setOutput(constantOutput());
		check(output.compileShaders(globals, tileStack(stale)) != null, "Baked numeric output did not match in the browser");
		#else
		check(output.compileShaders(globals, stack) != null, "Dynamic build could not link an undeclared stack");
		var cache = hxsl.Cache.get();
		check(cache.getLinkShader([Value("output.color")]) != cache.getLinkShader([Value("output.color")], "other.position"),
			"Distinct vertex output names collided in link shader cache");
		var nestedA = cache.getLinkShader([Vec4([Vec3([Const(0.25), Const(0.5), Const(0.75)]), Const(1.0)])]);
		var nestedB = cache.getLinkShader([Vec4([Vec3([Const(0.75), Const(0.5), Const(0.75)]), Const(1.0)])]);
		check(nestedA != nestedB, "Nested constant outputs collided in link shader cache");
		#end
	}

	static inline function now() return js.Browser.window.performance.now();

	static inline function phase( name : String ) {
		js.Syntax.code("globalThis.fixturePhase = {0}", name);
	}

	override function render( e : h3d.Engine ) {
		var started = now();
		var odd = !recovery && frames % 2 != 0;
		material.gain = odd ? 0.25 : 0.125;
		alias.gain = odd ? 0.125 : 0.25;
		s2d.setElapsedTime(0);
		phase(recovery ? "restored" : frames == 0 ? "first" : "steady");
		super.render(e);
		#if heaps_webgl_prelinked
		if( js.Syntax.code("globalThis.fixtureRetryPassed") ) return;
		#end
		if( recovery ) {
			if( !recovered ) {
				capture(e);
				check(hashes[0] == hashes[2], "Restored frame pixels changed");
				recovered = true;
				report();
			}
			return;
		}
		if( frames == 0 ) firstFrameMs = now() - started;
		if( frames < 2 ) capture(e);
		if( frames > 8 ) intervals.push(started - previous);
		previous = started;
		if( ++frames == 129 ) haxe.Timer.delay(loseContext, 0);
	}

	function loseContext() {
		var ext : js.html.webgl.extension.WEBGLLoseContext = cast driver.gl.getExtension("WEBGL_lose_context");
		check(ext != null, "Expected WEBGL_lose_context");
		canvas.addEventListener("webglcontextlost", e -> {
			check(e.defaultPrevented, "Expected recoverable WebGL loss");
			haxe.Timer.delay(() -> ext.restoreContext(), 100);
		}, { once : true });
		ext.loseContext();
	}

	override function onContextLost() {
		recovery = true;
		#if heaps_webgl_prelinked
		if( warm ) {
			phase("recoveryPrepare");
			recoveryPrepared = driver.prepareWebShaders();
			check(recoveryPrepared == prepared, "Restored context had a stale program cache");
		}
		#end
	}

	function capture( e : h3d.Engine ) {
		var bytes = new js.lib.Uint8Array(e.width * e.height * 4);
		driver.gl.readPixels(0, 0, e.width, e.height, GL.RGBA, GL.UNSIGNED_BYTE, bytes);
		check(driver.gl.getError() == GL.NO_ERROR, "WebGL error after draw");
		function pixel( x : Int, y : Int ) {
			var i = ((e.height - 1 - y) * e.width + x) * 4;
			return bytes[i] << 16 | bytes[i + 1] << 8 | bytes[i + 2];
		}
		var particlePixels = 0;
		for( y in 32...64 )
			for( x in 60...100 )
				if( pixel(x, y) == 0xFFFF00 )
					particlePixels++;
		var sampled = [pixel(10, 10), pixel(42, 10), pixel(74, 10), pixel(10, 42), pixel(40, 40), particlePixels];
		check(sampled[0] >> 16 > (sampled[0] >> 8 & 255), "Left material lost its red overlay");
		check(sampled[1] >> 16 < (sampled[1] >> 8 & 255), "Right material lost its green overlay");
		check(sampled[3] != 0 && sampled[3] >> 16 == (sampled[3] & 255), "Color matrix did not produce gray");
		check(sampled[4] == 0x0000FF && particlePixels > 0,
			"Sprite batching or particles did not draw: " + sampled);
		var lodColor = pixel(106, 10);
		check(lodColor == 0xFF00FF, "Unexpected vertex LOD color: " + StringTools.hex(lodColor, 6));
		colors.push(sampled);
		hashes.push(haxe.crypto.Md5.make(haxe.io.Bytes.ofData(bytes.buffer)).toHex());
		drawCalls.push(e.drawCalls);
		switches.push(e.shaderSwitches);
		verifyCopy();
	}

	function verifyCopy() {
		var target = new h3d.mat.Texture(1, 1, [Target]);
		function targetColor() {
			var pixels = target.capturePixels();
			var color = pixels.getPixel(0, 0) & 0xFFFFFF;
			pixels.dispose();
			return color;
		}
		function copyColor( source : h3d.mat.Texture, ?fromMip : Int ) {
			// A blend mode exercises the fullscreen shader instead of a driver copy.
			Copy.run(source, target, Alpha, null, null, null, fromMip);
			return targetColor();
		}
		check(copyColor(h3d.mat.Texture.fromColor(0x00FF00)) == 0x00FF00, "Single-level Copy lost its source color");
		if( js.Browser.location.search.indexOf("mipCopy=1") >= 0 ) {
			var source = new h3d.mat.Texture(4, 4, [MipMapped, ManualMipMapGen]);
			var mipColors = [0xFFFF0000, 0xFF0000FF, 0xFF00FFFF];
			for( level in 0...source.mipLevels ) {
				var size = source.width >> level;
				var pixels = hxd.Pixels.alloc(size, size, RGBA);
				pixels.clear(mipColors[level]);
				source.uploadPixels(pixels, level);
				pixels.dispose();
			}
			var direct = new Copy();
			direct.shader.texture = source;
			engine.pushTarget(target, 0, 0, NotBound);
			direct.render();
			engine.popTarget();
			check(targetColor() == 0xFF0000, "Direct Copy selected a minified level");
			check(copyColor(source) == 0xFF0000, "Mipmapped Copy selected a minified level");
			if( @:privateAccess driver.shaderVersion == 300 )
				check(copyColor(source, 1) == 0x0000FF, "Copy lost its requested source mip");
			source.dispose();
		}
		target.dispose();
	}

	function report() {
		exerciseMiss();
		check(colors[0][0] != colors[1][0] && colors[0][1] != colors[1][1], "Animated uniforms did not affect both materials");
		intervals.sort(Reflect.compare);
		var linkProfile : Int = @:privateAccess driver.shaderVersion;
		var result = {
			hashes : hashes, colors : colors, drawCalls : drawCalls, switches : switches,
			firstFrameMs : firstFrameMs, prepareMs : prepareMs, prepared : prepared,
			recoveryPrepared : recoveryPrepared, profile : linkProfile, frames : intervals.length,
			p95 : intervals[Math.ceil(intervals.length * 0.95) - 1],
			p99 : intervals[Math.ceil(intervals.length * 0.99) - 1],
		};
		js.Syntax.code("globalThis.fixtureResult = {0}", result);
	}

	static function main() {
		h3d.impl.GlDriver.ALLOW_WEBGL2 = js.Browser.location.search.indexOf("profile=100") < 0;
		new WebGLPrelinkedShaderTest();
	}
	#end
}
