// Run (web): haxe -cp . -cp tests -lib format -main HxslSourceReloadTest -dce full --js /tmp/heaps-hxsl-reload.js
// Serve an HTML file with <script defer src="heaps-hxsl-reload.js"></script> in Chromium. Compare the PASS pixel hash
// and the generated JS with and without -D heaps_no_shader_live_reload. Add -D source_map for the reachability audit.
// Run (source edit): haxe -cp . -cp tests -lib format -cp "$HSCRIPT_DIR" -D hscript --run HxslSourceReloadTest "$(realpath --relative-to=tests "$(mktemp -d)")"
// Use hscript e981f57b0a35f8b7d6a5b89cae8f696daa6028fb. Repeat with -D heaps_no_shader_live_reload before --run.

#if js
import h3d.impl.GlDriver;
import js.Browser;
import js.lib.Uint8Array;
import js.html.webgl.RenderingContext as GL;
#end

class HxslSourceReloadFixture extends hxsl.Shader {
	static var SRC = {
		@const var key0 : Int;
		@const var key1 : Int;
		@const var key2 : Int;
		@const var key3 : Int;
		var pixelColor : Vec4;
		function fragment() {
			if( key0 == 255 && key1 == 255 && key2 == 255 && key3 == 255 )
				pixelColor.r *= 0.5;
		}
	};

	public function setAllConstantBits() {
		key0 = key1 = key2 = key3 = 255;
	}
}

#if js
class HxslSourceReloadTest extends hxd.App {
	var checked = false;

	static function main() {
		var canvas = Browser.document.createCanvasElement();
		canvas.id = "webgl";
		canvas.width = canvas.height = 32;
		Browser.document.body.appendChild(canvas);
		new HxslSourceReloadTest();
	}

	override function init() {
		var sprite = new h2d.Bitmap(h2d.Tile.fromColor(0xFF8000, 16, 16), s2d);
		var shader = new HxslSourceReloadFixture();
		shader.setAllConstantBits();
		sprite.addShader(shader);
	}

	override function render(e : h3d.Engine) {
		super.render(e);
		if( checked ) return;
		var gl = @:privateAccess (cast e.driver : GlDriver).gl;
		var width = gl.drawingBufferWidth;
		var height = gl.drawingBufferHeight;
		var pixels = new Uint8Array(width * height * 4);
		gl.readPixels(0, 0, width, height, GL.RGBA, GL.UNSIGNED_BYTE, pixels);
		if( gl.getError() != GL.NO_ERROR ) throw "WebGL readback failed";

		var sample = ((height - 3) * width + 2) * 4;
		if( Math.abs(pixels[sample] - 128) > 1 || pixels[sample + 1] != 128 || pixels[sample + 2] != 0 || pixels[sample + 3] != 255 )
			throw "The baked tint shader did not shade the sprite";

		var bytes = haxe.io.Bytes.ofData(pixels.buffer);
		Browser.document.title = "PASS " + haxe.crypto.Sha256.make(bytes).toHex();
		checked = true;
	}
}
#else
class HxslSourceReloadTest {
	static function main() {
		var dir = Sys.args()[0];
		if( dir == null || dir == "" )
			throw "Pass a fresh directory for the shader source";
		var path = haxe.io.Path.join([haxe.io.Path.directory(Sys.programPath()), dir, "HxslSourceReloadTest.hx"]);
		if( sys.FileSystem.exists(path) )
			throw 'Refusing to overwrite $path';
		var source = "class HxslSourceReloadFixture extends hxsl.Shader {
			static var SRC = {
				@const var key0 : Int;
				@const var key1 : Int;
				@const var key2 : Int;
				@const var key3 : Int;
				var pixelColor : Vec4;
				function fragment() {
					if( key0 == 255 && key1 == 255 && key2 == 255 && key3 == 255 )
						pixelColor.r *= 0.5;
				}
			};
		}";
		sys.io.File.saveContent(path, source);
		hxd.fs.SourceLoader.addLivePath(dir);
		var shader = new HxslSourceReloadFixture();
		var globals = new hxsl.Globals();
		shader.updateConstants(globals);
		shader.setAllConstantBits();
		shader.updateConstants(globals);
		var initialInstance = @:privateAccess shader.instance;
		if( initialInstance == null || (@:privateAccess shader.constBits) != -1 )
			throw "Expected a shader instance with all 32 constant bits set";
		var shared = @:privateAccess shader.shader;
		var initial = shared.data;
		var entry : hxd.fs.LocalFileSystem.LocalEntry = cast hxd.fs.SourceLoader.resolve("HxslSourceReloadTest.hx");
		var shouldReload = #if heaps_no_shader_live_reload false #else true #end;
		if( (@:privateAccess entry.watchCallback != null) != shouldReload )
			throw "Unexpected shader source watcher state";

		// Allow the source timestamp to advance before writing a new shader body.
		haxe.Timer.delay(function() {
			sys.io.File.saveContent(path, StringTools.replace(source, "0.5", "0.25"));
			var started = haxe.Timer.stamp();
			var poll = new haxe.Timer(50);
			poll.run = function() {
				if( shared.data != initial ) {
					if( !shouldReload ) throw "The release shader reloaded";
					shader.updateConstants(globals);
					var reloaded = @:privateAccess shader.instance;
					if( reloaded == null || reloaded == initialInstance )
						throw "The shader instance did not refresh";
					if( hxsl.Printer.shaderToString(reloaded.shader).indexOf("0.25") < 0 )
						throw "The shader instance is missing the edited body";
					finish(path);
				}
				if( haxe.Timer.stamp() - started > 3 ) {
					if( shouldReload ) throw "The shader did not reload";
					shader.updateConstants(globals);
					if( (@:privateAccess shader.instance) != initialInstance )
						throw "The release shader instance changed";
					finish(path);
				}
			};
		}, 1100);
	}

	static function finish(path : String) {
		sys.FileSystem.deleteFile(path);
		Sys.println("PASS shader source reload");
		Sys.exit(0);
	}
}
#end
