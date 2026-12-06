package hxd;

/**
	Base class for an application with a 2D scene, input, and a frame loop.

	Extend this class for a 2D-only web build with full dead code elimination.
	Override `init` to set up the scene and `update` for per-frame logic.
**/
class App2D implements h3d.IDrawable {

	/**
		Rendering engine.
	**/
	public var engine(default,null) : h3d.Engine;

	/**
		Default 2D scene.
	**/
	public var s2d(default,null) : h2d.Scene;

	/**
		Input event listener collection.
		The 2D scene is added to it by default.
	**/
	public var sevents(default,null) : hxd.SceneEvents;

	var isDisposed : Bool;

	static var UI_CLEAR_COLOR = new h3d.Vector4(0, 0, 0, 0);

	public function new() {
		var engine = h3d.Engine.getCurrent();
		if( engine != null ) {
			this.engine = engine;
			engine.onReady = setup;
			haxe.Timer.delay(setup, 0);
		} else {
			hxd.System.start(function() {
				this.engine = engine = @:privateAccess new h3d.Engine();
				engine.onReady = setup;
				engine.init();
			});
		}
	}

	/**
		Screen resize callback.

		By default does nothing. Override this method to provide custom on-resize logic.
	**/
	@:dox(show)
	function onResize() {
	}

	/**
		Switch the 2D scene with another instance for rendering and event handling.
		If you call disposePrevious, it will call dispose() on the previous scene.
	**/
	public function setScene( scene : hxd.SceneEvents.InteractiveScene, disposePrevious = true ) {
		var new2D = Std.downcast(scene, h2d.Scene);
		if( new2D == null ) {
			if( disposePrevious ) throw "Can't dispose previous scene";
			return;
		}
		sevents.removeScene(s2d);
		sevents.addScene(scene, 0);
		if( disposePrevious )
			s2d.dispose();
		s2d = new2D;
	}

	/**
	 * When using multiple applications, select the one that receives frame updates.
	**/
	public function setCurrent() {
		engine = h3d.Engine.getCurrent(); // if was changed
		isDisposed = false;
		engine.onReady = staticHandler; // in case we have another pending app
		engine.onContextLost = onContextLost;
		engine.onResized = function() {
			if( s2d == null ) return; // if disposed
			s2d.checkResize();
			onResize();
		};
		hxd.System.setLoop(mainLoop);
	}

	function onContextLost() {
	}

	function setScene2D( s2d : h2d.Scene, disposePrevious = true ) {
		sevents.removeScene(this.s2d);
		sevents.addScene(s2d,0);
		if( disposePrevious )
			this.s2d.dispose();
		this.s2d = s2d;
		s2d.mark = mark;
	}

	public function render(e:h3d.Engine) {
		var upscaling = e.driver.upscaling;
		switch( upscaling.getFrameGenUIMode() ) {
		case HudLess:
			upscaling.markFrameGenHudless();
			s2d.render(e);
		case UITexture if( upscaling.getFrameGenUITarget() != null ):
			e.pushTarget(upscaling.getFrameGenUITarget());
			e.clearF(UI_CLEAR_COLOR);
			s2d.render(e);
			e.popTarget();
			upscaling.compositeFrameGenUI();
		default:
			s2d.render(e);
		}
	}

	function mark(name : String) {
	}

	function setup() {
		var initDone = false;
		engine.onReady = staticHandler;
		engine.onContextLost = onContextLost;
		engine.onResized = function() {
			if( s2d == null ) return; // if disposed
			s2d.checkResize();
			if( initDone ) onResize();
		};
		setupScenes();
		loadAssets(function() {
			initDone = true;
			init();
			hxd.Timer.skip();
			mainLoop();
			hxd.System.setLoop(mainLoop);
			engine.driver.present();
			hxd.Key.initialize();
		});
	}

	function setupScenes() {
		s2d = new h2d.Scene();
		s2d.mark = mark;
		sevents = new hxd.SceneEvents();
		sevents.addScene(s2d);
	}

	function dispose() {
		engine.onResized = staticHandler;
		engine.onContextLost = staticHandler;
		isDisposed = true;
		disposeScenes();
		if( sevents != null ) sevents.dispose();
	}

	function disposeScenes() {
		if( s2d != null ) s2d.dispose();
	}

	/**
		Load assets asynchronously.

		Called during application setup. By default immediately calls `onLoaded`.
		Override this method to provide asynchronous asset loading logic.

		@param onLoaded a callback that should be called by the overriden
		                method when loading is complete
	**/
	@:dox(show)
	function loadAssets( onLoaded : Void->Void ) {
		onLoaded();
	}

	/**
		Initialize application.

		Called during application setup after `loadAssets` completed.
		By default does nothing. Override this method to provide application initialization logic.
	**/
	@:dox(show)
	function init() {
	}

	function mainLoop() {
		hxd.Timer.update();
		sevents.checkEvents();
		if( isDisposed ) return;
		update(hxd.Timer.dt);
		if( isDisposed ) return;
		var dt = hxd.Timer.dt; // fetch again in case it's been modified in update()
		setSceneElapsedTime(dt);
		engine.render(this);
	}

	function setSceneElapsedTime(dt : Float) {
		if( s2d != null ) s2d.setElapsedTime(dt);
	}

	/**
		Update application.

		Called each frame right before rendering.
		First call is done after the application is set up (so `loadAssets` and `init` are called).

		@param dt Time elapsed since last frame, normalized.
	**/
	@:dox(show)
	function update( dt : Float ) {
	}

	static function staticHandler() {}

}
