// Run: haxe -cp . -cp tests -lib format --main SceneViewportTest --js test.js && node test.js
// h2d.Scene.checkResize must give pointer conversion (offsetX/Y) the placement the scene is drawn with (viewportX/Y).
@:access(h2d.Scene)
@:access(h3d.Engine)
@:access(h2d.RenderContext)
class SceneViewportTest {

	static function main() {
		// checkResize only reads the size of the current engine: no window, no driver
		var engine : h3d.Engine = Type.createEmptyInstance(h3d.Engine);
		h3d.Engine.CURRENT = engine;
		var scene : h2d.Scene = Type.createEmptyInstance(h2d.Scene);
		var aligns : Array<h2d.Scene.ScaleModeAlign> = [null, Left, Right, Center, Top, Bottom];
		var count = 0;
		function check( mode : h2d.Scene.ScaleMode ) {
			scene.scaleMode = mode;
			var drawnX = (scene.viewportX + 1) * engine.width / 2;
			var drawnY = (scene.viewportY + 1) * engine.height / 2;
			if( Math.abs(drawnX - scene.offsetX) > 1e-6 || Math.abs(drawnY - scene.offsetY) > 1e-6 )
				throw '$mode in ${engine.width}x${engine.height}: drawn at $drawnX,$drawnY but offset is ${scene.offsetX},${scene.offsetY}';
			count++;
		}
		for( w in 1900...1960 ) for( h in [1080, 1087, 1091, 1107] ) {
			engine.width = w;
			engine.height = h;
			for( ha in aligns ) for( va in aligns ) {
				for( zoom in [1, 2, 3, 6, 1.5] )
					check(Fixed(320, 180, zoom, ha, va));
				check(LetterBox(320, 180, false, ha, va));
				check(LetterBox(320, 180, true, ha, va));
			}
		}

		// the example of the report: an 11 px margin is less than two scene pixels, so nothing is left above
		engine.width = 1920;
		engine.height = 1091;
		scene.scaleMode = Fixed(320, 180, 6);
		if( scene.offsetY != 0 ) throw 'offsetY=${scene.offsetY}, expected 0';
		engine.height = 1107;
		scene.checkResize();
		if( scene.offsetY != 12 ) throw 'offsetY=${scene.offsetY}, expected 12';
		trace('ok ($count placements)');
		checkCameraClipping(engine, scene);
	}

	static function checkCameraClipping( engine : h3d.Engine, scene : h2d.Scene ) {
		var driver : ScissorDriver = Type.createEmptyInstance(ScissorDriver);
		engine.driver = driver;
		var ctx = new ScissorContext(scene);
		ctx.engine = engine;
		ctx.baseFlipY = ctx.targetFlipY = 1;
		var target : h3d.mat.Texture = Type.createEmptyInstance(h3d.mat.Texture);
		@:privateAccess target.width = 48;
		@:privateAccess target.height = 32;
		scene._cameras = [];
		var left = new h2d.Camera(scene);
		left.setRawViewport(0, 0, 0.5, 1);
		var right = new h2d.Camera(scene);
		right.setRawViewport(0.5, 0, 0.5, 1);
		right.clipViewport = true;

		inline function expect( step : String, x : Int, y : Int, w : Int, h : Int ) {
			var expected = '$x,$y ${w}x$h';
			if( driver.scissor != expected ) throw '$step: scissor ${driver.scissor}, expected $expected';
		}

		for( width in [128, 161] ) {
			engine.width = width;
			engine.height = width == 128 ? 80 : 96;
			scene.scaleMode = Resize;
			ctx.viewA = scene.viewportA;
			ctx.viewB = ctx.viewC = 0;
			ctx.viewD = scene.viewportD;
			ctx.viewX = scene.viewportX;
			ctx.viewY = scene.viewportY;
			left.sync(ctx, true);
			right.sync(ctx, true);
			engine.setRenderZone();

			var rightX = Math.round(width / 2);
			var rightWidth = width - rightX;
			left.enter(ctx);
			expect("left camera", 0, 0, -1, -1);
			left.exit(ctx);
			right.enter(ctx);
			expect("right camera", rightX, 0, rightWidth, engine.height);
			ctx.clipRenderZone(-4, 2, 12, 10);
			expect("mask overlapping right viewport", rightX, 2, 8, 10);
			ctx.popRenderZone();
			expect("after mask", rightX, 0, rightWidth, engine.height);
			ctx.pushTarget(target);
			expect("after switching to a texture target", 0, 0, -1, -1);
			ctx.popTarget();
			expect("after returning to the camera target", rightX, 0, rightWidth, engine.height);
			right.exit(ctx);
			expect("after right camera", 0, 0, -1, -1);

			right.setPosition(12, 6);
			right.setScale(2, 2);
			right.sync(ctx);
			right.enter(ctx);
			expect("after panning and zooming", rightX, 0, rightWidth, engine.height);
			right.exit(ctx);
			right.setPosition(0, 0);
			right.setScale(1, 1);
		}

		engine.pushTarget(target);
		right.sync(ctx);
		right.enter(ctx);
		expect("camera on a texture target", 24, 0, 24, 32);
		right.exit(ctx);
		engine.popTarget();
		trace("ok (camera viewport clipping)");
	}

}

private class ScissorContext extends h2d.RenderContext {
	override function initShaders( shaders ) {
		// The recording driver only handles render zones and target changes.
	}
}

private class ScissorDriver extends h3d.impl.Driver {
	public var scissor : String;

	override function setRenderZone( x : Int, y : Int, width : Int, height : Int ) {
		scissor = '$x,$y ${width}x$height';
	}
}
