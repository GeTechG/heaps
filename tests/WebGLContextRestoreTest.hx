// Run: haxe -cp . -cp tests -lib format --main WebGLContextRestoreTest --js /tmp/heaps-webgl-restore-test.js
// Load <script defer src="heaps-webgl-restore-test.js"></script> from an HTML file in /tmp in Chromium.
// The page title reports PASS in WebGL 2. Load with ?webgl1 to check WebGL 1.
import h3d.impl.GlDriver;
import h3d.mat.Texture;
import js.Browser;
import js.html.webgl.GL2;
import js.html.webgl.extension.WEBGLLoseContext;

class WebGLContextRestoreTest extends hxd.App {

	var gl : GL2;
	var extension : WEBGLLoseContext;
	var target : Texture;
	var originalPixels : haxe.io.Bytes;
	var lossRequested = false;
	var lossPrevented = false;
	var restored = false;
	var resetCount = 0;
	var finished = false;

	static function main() {
		GlDriver.ALLOW_WEBGL2 = Browser.location.search != "?webgl1";
		var canvas = Browser.document.createCanvasElement();
		canvas.id = "webgl";
		canvas.width = canvas.height = 16;
		Browser.document.body.appendChild(canvas);
		new WebGLContextRestoreTest();
	}

	override function init() {
		gl = (cast engine.driver : GlDriver).gl;
		var version : String = gl.getParameter(GL2.VERSION);
		check(StringTools.startsWith(version, GlDriver.ALLOW_WEBGL2 ? "WebGL 2" : "WebGL 1"), 'Unexpected context: $version');
		extension = cast gl.getExtension("WEBGL_lose_context");
		check(extension != null, "WEBGL_lose_context is unavailable");
		var canvas = Browser.document.getElementById("webgl");
		canvas.addEventListener("webglcontextlost", event -> {
			lossPrevented = event.defaultPrevented;
			// Let the fixture reach the restore event even on drivers that fail to cancel the loss.
			event.preventDefault();
			haxe.Timer.delay(extension.restoreContext, 100);
		}, { once: true });
		canvas.addEventListener("webglcontextrestored", _ -> restored = true, { once: true });
		target = new Texture(16, 16, [Target]);
		var bitmap = new h2d.Bitmap(h2d.Tile.fromTexture(Texture.fromColor(0xE02040)), s2d);
		bitmap.scale(8);
	}

	override function onContextLost() {
		super.onContextLost();
		resetCount++;
		checkError("while recovering the engine");
	}

	override function render(e : h3d.Engine) {
		super.render(e);
		if( finished || (lossRequested && !restored) )
			return;

		if( restored ) {
			check(resetCount == 1, 'App reset hook called $resetCount times');
			check(lossPrevented, "The driver did not cancel the loss event");
		}
		checkError("drawing the scene");
		s2d.drawTo(target);
		var pixels = target.capturePixels();
		check((pixels.getPixel(2, 2) & 0xFFFFFF) == 0xE02040, "The render target has the wrong color");
		if( restored )
			check(pixels.bytes.compare(originalPixels) == 0, "The restored render target differs from the original");
		else
			originalPixels = pixels.bytes;
		pixels.dispose();
		checkError("drawing into the render target");
		if( restored ) {
			originalPixels = null;
			finished = true;
			Browser.document.title = "PASS";
		} else {
			lossRequested = true;
			haxe.Timer.delay(extension.loseContext, 0);
		}
	}

	function checkError(stage : String) {
		var error = gl.getError();
		check(error == GL2.NO_ERROR, 'WebGL error $error $stage');
	}

	function check(condition : Bool, message : String) {
		if( condition )
			return;
		finished = true;
		Browser.document.title = 'FAIL: $message';
		throw message;
	}
}
