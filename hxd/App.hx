package hxd;

/**
	Base class for a Heaps application.

	This class contains code to set up a typical Heaps app,
	including 3D and 2D scene, input, update and loops.

	It's designed to be a base class for an application entry point,
	and provides several methods for overriding, in which we can plug
	custom code. See API documentation for more information.
**/
class App extends App2D {

	/**
		Default 3D scene.
	**/
	public var s3d(default,null) : h3d.scene.Scene;

	/**
		Switch either the 2d or 3d scene with another instance, both in terms of rendering and event handling.
		If you call disposePrevious, it will call dispose() on the previous scene.
	**/
	override public function setScene( scene : hxd.SceneEvents.InteractiveScene, disposePrevious = true ) {
		var new3D = Std.downcast(scene, h3d.scene.Scene);
		if( new3D == null ) {
			super.setScene(scene, disposePrevious);
			return;
		}
		sevents.removeScene(s3d);
		sevents.addScene(scene);
		if( disposePrevious )
			s3d.dispose();
		s3d = new3D;
	}

	function setScene3D( s3d : h3d.scene.Scene, disposePrevious = true ) {
		sevents.removeScene(this.s3d);
		sevents.addScene(s3d);
		if ( disposePrevious )
			this.s3d.dispose();
		this.s3d = s3d;
	}

	override function setupScenes() {
		s3d = new h3d.scene.Scene();
		super.setupScenes();
		sevents.addScene(s3d);
	}

	override function onContextLost() {
		if( s3d != null ) s3d.onContextLost();
	}

	override public function render(e:h3d.Engine) {
		s3d.render(e);
		super.render(e);
	}

	override function mark(name : String) {
		s3d.mark(name);
	}

	override function disposeScenes() {
		super.disposeScenes();
		if( s3d != null ) s3d.dispose();
	}

	override function setSceneElapsedTime(dt : Float) {
		super.setSceneElapsedTime(dt);
		if( s3d != null ) s3d.setElapsedTime(dt);
	}

}
