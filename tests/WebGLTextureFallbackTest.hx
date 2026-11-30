// Run: haxe -cp . -cp tests -lib format --main WebGLTextureFallbackTest --js /tmp/heaps-webgl-test.js
// Load <script defer src="heaps-webgl-test.js"></script> from an HTML file in /tmp in Chromium.
// The page reports PASS for WebGL 2. Load it with ?webgl1 or ?webgl1-no-depth
// to test the fallback with the optional depth texture extension available or disabled.

import h3d.impl.GlDriver;
import h3d.mat.Texture;
import js.Browser;
import js.html.webgl.GL;
import js.lib.Uint8Array;

class WebGLTextureFallbackTest extends hxd.App {
	static var forceWebGL1 : Bool;
	var gl : GL;

	static function main() {
		var mode = Browser.location.search;
		var disableDepthTextures = mode == "?webgl1-no-depth";
		forceWebGL1 = mode == "?webgl1" || disableDepthTextures;
		var canvas = Browser.document.createCanvasElement();
		canvas.id = "webgl";
		canvas.width = 16;
		canvas.height = 8;
		if( forceWebGL1 ) {
			var getContext = canvas.getContext;
			untyped canvas.getContext = function(kind, options) {
				if( kind == "webgl2" )
					return null;
				var context : GL = cast getContext(kind, options);
				if( context != null && kind == "webgl" && disableDepthTextures ) {
					var getExtension = context.getExtension;
					untyped context.getExtension = function(name) {
						return name == "WEBGL_depth_texture" ? null : getExtension(name);
					};
				}
				return context;
			};
		}
		Browser.document.body.appendChild(canvas);
		new WebGLTextureFallbackTest();
	}

	override function init() {
		gl = @:privateAccess (cast engine.driver : GlDriver).gl;
		var version : String = gl.getParameter(GL.VERSION);
		var expected = forceWebGL1 ? "WebGL 1.0" : "WebGL 2.0";
		if( !StringTools.startsWith(version, expected) )
			throw 'Expected $expected, got $version';
		if( Browser.location.search == "?webgl1-no-depth" && engine.driver.hasFeature(AllocDepthBuffer) )
			throw "Depth textures should be unavailable";

		var bmp = new hxd.BitmapData(4, 4);
		bmp.fill(0, 0, 4, 4, 0xFFFF0000);
		var bitmapTexture = new Texture(4, 4, [], RGBA);
		bitmapTexture.uploadBitmap(bmp);
		bmp.dispose();
		var red = new h2d.Bitmap(h2d.Tile.fromTexture(bitmapTexture), s2d);
		red.x = 1;
		red.y = 1;

		var pixelTexture = new Texture(4, 4, [MipMapped, ManualMipMapGen], RGBA);
		for( level in 0...pixelTexture.mipLevels ) {
			var size = pixelTexture.width >> level;
			var pixels = hxd.Pixels.alloc(size, size, RGBA);
			for( y in 0...size )
				for( x in 0...size )
					pixels.setPixel(x, y, 0xFF00FF00);
			pixelTexture.uploadPixels(pixels, level);
			pixels.dispose();
		}
		var green = new h2d.Bitmap(h2d.Tile.fromTexture(pixelTexture), s2d);
		green.x = 8;
		green.y = 1;
		checkError("upload");
	}

	override function render(e : h3d.Engine) {
		super.render(e);
		checkError("draw");
		checkPixel(2, 2, 255, 0);
		checkPixel(9, 2, 0, 255);
		Browser.document.title = "PASS";
	}

	function checkPixel(x : Int, y : Int, red : Int, green : Int) {
		var pixel = new Uint8Array(4);
		gl.readPixels(x, gl.drawingBufferHeight - 1 - y, 1, 1, GL.RGBA, GL.UNSIGNED_BYTE, pixel);
		checkError("readPixels");
		if( pixel[0] != red || pixel[1] != green || pixel[2] != 0 || pixel[3] != 255 )
			throw 'Unexpected pixel at ($x, $y): ${pixel[0]}, ${pixel[1]}, ${pixel[2]}, ${pixel[3]}';
	}

	function checkError(step : String) {
		var error = gl.getError();
		if( error != GL.NO_ERROR )
			throw '$step: GL error $error';
	}
}
