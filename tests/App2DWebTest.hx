// Run: haxe -cp . -cp tests -lib format -main App2DWebTest -dce full -D analyzer-optimize -D source-map -js /tmp/heaps-app2d.js
// Repeat with -D test_full_app and -js /tmp/heaps-full-app.js for the App baseline.
// Add -D test_scene_order to the full-App run to check mixed 3D and 2D render order.
// Load each script with defer in Chromium on a page containing <canvas id="webgl"></canvas>.
// The page reports PASS and JSON metrics. Use ?context-loss to also test loss and restore.

import js.Browser;
import js.html.CanvasElement;
import js.html.MouseEvent;
import js.html.webgl.RenderingContext as GL;
import js.html.webgl.extension.WEBGLLoseContext;

#if test_full_app
private typedef TestEntry = hxd.App;
#else
private typedef TestEntry = hxd.App2D;
#end

#if (test_full_app && test_scene_order)
private class OrderScene extends h3d.scene.Scene {
	override public function render(e : h3d.Engine) {
		super.render(e);
		e.clear(0xFFFF00FF);
	}
}
#end

class App2DWebTest extends TestEntry {

	var canvas : CanvasElement;
	var driver : h3d.impl.GlDriver;
	var target : h3d.mat.Texture;
	var right : h2d.Camera;
	var resizeCount = 0;
	var resetCount = 0;
	var clicks : Array<String> = [];
	var pixelHashes : Array<String> = [];
	var drawCounts : Array<Int> = [];
	var intervals : Array<Float> = [];
	var warmup = 30;
	var previousFrame : Float;
	var frameReady : Void -> Void;
	var recordFrames = false;

	static function check(condition : Bool, message : String) {
		if( !condition ) throw message;
	}

	override function init() {
		#if test_full_app
		check(s3d != null, "App must create its 3D scene before init");
		#if test_scene_order
		setScene(new OrderScene());
		#end
		#end
		canvas = cast Browser.document.getElementById("webgl");
		driver = cast engine.driver;
		engine.backgroundColor = 0x101010;
		setupScenes();
		frameReady = initialFrame;
	}

	function setupScenes() {
		var scene = new h2d.Scene();
		setScene(scene);
		check(s2d == scene, "Scene replacement did not take effect");
		s2d.camera.setRawViewport(0, 0, .5, 1);
		s2d.camera.clipViewport = true;
		right = new h2d.Camera(s2d);
		right.setRawViewport(.5, 0, .5, 1);
		right.clipViewport = true;

		var layers = new h2d.Layers(s2d);
		var green = new h2d.Bitmap(h2d.Tile.fromColor(0x00FF00, 20, 20));
		green.setPosition(20, 12);
		layers.add(green, 1);
		var red = new h2d.Bitmap(h2d.Tile.fromColor(0xFF0000, 80, 38));
		red.setPosition(4, 4);
		layers.add(red, 0);
		target = new h3d.mat.Texture(4, 4, [Target]);
		var batch = new h2d.SpriteBatch(h2d.Tile.fromTexture(target), layers);
		layers.add(batch, 2);
		for( i in 0...64 ) {
			var sprite = batch.alloc(batch.tile);
			sprite.x = 32 + i % 8 * 4;
			sprite.y = 8 + Std.int(i / 8) * 4;
		}
		var hit = new h2d.Interactive(20, 20, green);
		hit.onPush = e -> clicks.push('${Std.int(e.relX)},${Std.int(e.relY)}');
	}

	override function onResize() {
		resizeCount++;
	}

	override function onContextLost() {
		super.onContextLost();
		resetCount++;
	}

	override function render(e : h3d.Engine) {
		e.pushTarget(target);
		e.clear(0xFF0000FF);
		e.popTarget();
		super.render(e);
		if( frameReady != null ) {
			var callback = frameReady;
			frameReady = null;
			callback();
		}
		if( recordFrames ) {
			var now = Browser.window.performance.now();
			if( warmup > 0 ) {
				warmup--;
			} else {
				intervals.push(now - previousFrame);
				check(e.drawCalls == drawCounts[1], "Draw calls changed during steady rendering");
			}
			previousFrame = now;
			if( intervals.length == 180 ) {
				recordFrames = false;
				if( Browser.location.search == "?context-loss" )
					haxe.Timer.delay(loseContext, 0);
				else
					report();
			}
		}
	}

	function capture(label : String) {
		var width = engine.width;
		var height = engine.height;
		var bytes = new js.lib.Uint8Array(width * height * 4);
		driver.gl.readPixels(0, 0, width, height, GL.RGBA, GL.UNSIGNED_BYTE, bytes);
		function pixel(x : Int, y : Int) {
			var i = ((height - 1 - y) * width + x) * 4;
			return bytes[i] << 16 | bytes[i + 1] << 8 | bytes[i + 2];
		}
		for( offset in [0, width >> 1] ) {
			check(pixel(offset + 6, 6) == 0xFF0000, '$label lost the background sprite at $offset');
			check(pixel(offset + 24, 16) == 0x00FF00, '$label changed layer order at $offset');
			check(pixel(offset + 48, 12) == 0x0000FF, '$label lost the render target sprite at $offset');
		}
		var exposed = pixel((width >> 1) + 2, 6);
		#if (test_full_app && test_scene_order)
		check(exposed == 0xFF00FF, '$label is missing the exposed 3D scene');
		#else
		check(exposed == 0x101010, '$label did not clip the left viewport');
		#end
		pixelHashes.push(haxe.crypto.Md5.make(haxe.io.Bytes.ofData(bytes.buffer)).toHex());
		drawCounts.push(engine.drawCalls);
	}

	function click(x : Int, y : Int) {
		var rect = canvas.getBoundingClientRect();
		var clientX = Std.int(rect.left + x * rect.width / engine.width);
		var clientY = Std.int(rect.top + y * rect.height / engine.height);
		canvas.dispatchEvent(new MouseEvent("mousedown", {clientX: clientX, clientY: clientY, buttons: 1}));
		canvas.dispatchEvent(new MouseEvent("mouseup", {clientX: clientX, clientY: clientY}));
	}

	function initialFrame() {
		check(engine.width == 128 && s2d.width == 128, "Unexpected initial viewport width");
		capture("Initial frame");
		click(24, 16);
		frameReady = () -> {
			check(clicks.join(";") == "4,4", "Left viewport input missed the sprite");
			s2d.interactiveCamera = right;
			canvas.style.width = "160px";
		};
	}

	override function update(dt : Float) {
		if( resizeCount == 0 || engine.width != 160 || drawCounts.length != 1 ) return;
		check(s2d.width == 160, "The scene width did not follow the engine resize");
		frameReady = () -> {
			capture("Resized frame");
			click(104, 16);
			frameReady = () -> {
				check(clicks.join(";") == "4,4;4,4", "Resized right viewport input missed the sprite");
				recordFrames = true;
			};
		};
	}

	function loseContext() {
		var extension : WEBGLLoseContext = cast driver.gl.getExtension("WEBGL_lose_context");
		check(extension != null, "WEBGL_lose_context is required");
		canvas.addEventListener("webglcontextlost", event -> {
			check(event.defaultPrevented, "The driver did not allow WebGL context restoration");
			check(driver.gl.isContextLost(), "The WebGL context was not lost");
			haxe.Timer.delay(extension.restoreContext, 100);
		}, {once: true});
		canvas.addEventListener("webglcontextrestored", _ -> frameReady = restoredFrame, {once: true});
		extension.loseContext();
	}

	function restoredFrame() {
		check(resetCount == 1, "The restored WebGL context did not reach the app reset hook");
		capture("Restored frame");
		check(driver.gl.getError() == GL.NO_ERROR, "The restored context reported a WebGL error");
		check(pixelHashes[1] == pixelHashes[2], "Restored pixels differ from the frame before loss");
		check(drawCounts[1] == drawCounts[2], "Restored draw count differs from the frame before loss");
		report();
	}

	function report() {
		intervals.sort(Reflect.compare);
		Browser.document.body.appendChild(Browser.document.createPreElement()).textContent = "PASS " + haxe.Json.stringify({
			pixels: pixelHashes,
			drawCalls: drawCounts,
			input: clicks,
			resetCount: resetCount,
			p95: intervals[Math.ceil(intervals.length * .95) - 1],
			p99: intervals[Math.ceil(intervals.length * .99) - 1],
		});
	}

	static function main() {
		var canvas : CanvasElement = cast Browser.document.getElementById("webgl");
		canvas.style.width = "128px";
		canvas.style.height = "80px";
		hxd.Window.getInstance().useScreenPixels = false;
		new App2DWebTest();
	}

}
