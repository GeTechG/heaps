package hxd;

import js.Browser;
import hxd.impl.MouseMode;

enum DisplayMode {
	Windowed;
	Borderless;
	Fullscreen;
	FullscreenResize;
}

private class NativeDroppedFile extends hxd.DropFileEvent.DroppedFile {

	public function new( native : js.html.File ) {
		super(native.name);
		this.native = native;
	}

	public function getBytes( callback : ( data : haxe.io.Bytes ) -> Void ) {
		var reader = new js.html.FileReader();
		reader.onload = (_) -> callback(haxe.io.Bytes.ofData(reader.result));
		reader.onerror = (_) -> callback(null);
		reader.readAsArrayBuffer(native);
	}

}

class Window {

	var resizeEvents : List<Void -> Void>;
	var eventTargets : List<Event -> Void>;
	var dropTargets : List<DropFileEvent -> Void>;

	public var x(get, never) : Int;
	public var y(get, never) : Int;
	public var width(get, never) : Int;
	public var height(get, never) : Int;
	public var mouseX(get, never) : Int;
	public var mouseY(get, never) : Int;
	@:deprecated("Use mouseMode = AbsoluteUnbound(true)")
	public var mouseLock(get, set) : Bool;
	/**
		If set, will restrain the mouse cursor within the window boundaries.
	**/
	public var mouseClip(get, set) : Bool;
	/**
		Set the mouse movement input handling mode.

		@see `hxd.impl.MouseMode` for more details on each mode.
	**/
	public var mouseMode(default, set) : MouseMode = Absolute;
	public var vsync(get, set) : Bool;
	public var isFocused(get, never) : Bool;
	public var propagateKeyEvents : Bool;

	public var title(get, set) : String;
	public var displayMode(get, set) : DisplayMode;

	var curMouseX : Float = 0.;
	var curMouseY : Float = 0.;
	var pointerLockTarget : js.html.Element;

	var canvas : js.html.CanvasElement;
	var customCanvas : Bool;
	// window of the canvas when the window events were bound
	var boundWindow : js.html.Window;
	var element : js.html.EventTarget;
	var canvasPos : { var width(default, never) : Float; var height(default, never) : Float; var left(default, never) : Float; var top(default, never) : Float; };

	var curW : Int;
	var curH : Int;

	var focused : Bool;
	var observer : Dynamic;

	var lastPointerId : Int;

	/**
		When enabled, the browser zoom does not affect the canvas.
		(default : true)
	**/
	public var useScreenPixels : Bool = js.Browser.supported;
	/**
		Sets the maximum pixel ratio that will be used (only applicable with useScreenPixels enabled).
		(default : Browser.window.devicePixelRatio)
	**/
	public var maxPixelRatio : Float = js.Browser.window.devicePixelRatio;
	/**
		When enabled, the user click event on the canvas that would trigger mouse capture to be enabled would be discarded.
		(default : true)
	**/
	public var discardMouseCaptureEvent : Bool = true;
	var discardMouseUp : Int = -1;
	var canLockMouse : Bool = true;
	// browsers fire composition events only on a focused editable element: created by the first setTextInputArea or startTextInput
	var textArea : js.html.TextAreaElement;
	var textInputStopped : Bool = false;
	var composing : Bool = false;
	// last character of a commit, until its key is released: WebKit sends a dead key's commit again as a keypress
	// whose default inserts the key that ended the composition, which then comes as input
	var committedChar = -1;

	public function new( ?canvas : js.html.CanvasElement, ?globalEvents ) : Void {
		customCanvas = canvas != null;
		eventTargets = new List();
		resizeEvents = new List();
		dropTargets = new List();

		if( !js.Browser.supported ) {
			canvasPos = { "width":0, "top":0, "left":0, "height":0 };
			return;
		}

		if( canvas == null ) {
			canvas = cast js.Browser.document.getElementById("webgl");
			if( canvas == null ) throw "Missing canvas #webgl";
			if( canvas.getAttribute("globalEvents") == "1" )
				globalEvents = true;
		}

		this.canvas = canvas;
		this.propagateKeyEvents = globalEvents;

		var propagate = canvas.getAttribute("propagateKeyEvents");
		if (propagate != null) {
			this.propagateKeyEvents = propagate != "0" && propagate != "false";
		}

		focused = globalEvents;
		var win = canvas.ownerDocument.defaultView ?? js.Browser.window;
		element = globalEvents ? win : canvas;
		canvasPos = canvas.getBoundingClientRect();
		if( customCanvas ) {
			canvas.addEventListener("mousemove", onMouseMove);
		}

		bindElementEvents();
		bindWindowEvents(win);

		canvas.addEventListener("contextmenu", onCanvasContextMenu);
		if( globalEvents ) {
			// make first mousedown on canvas trigger event
			canvas.addEventListener("mousedown", onCanvasMouseDown);
		} else {
			// allow focus
			if( canvas.getAttribute("tabindex") == null )
				canvas.setAttribute("tabindex","1");
			canvas.style.outline = 'none';
		}
		curW = this.width;
		curH = this.height;
	}

	function onCanvasContextMenu( e : js.html.MouseEvent ) {
		e.stopPropagation();
		if (e.button == 2) {
			e.preventDefault();
		}
		return false;
	}

	function onCanvasMouseDown( e : js.html.MouseEvent ) {
		onMouseDown(e);
		e.stopPropagation();
		e.preventDefault();
	}

	function onGlobalContextMenu( e : js.html.MouseEvent ) {
		e.stopPropagation();
		e.preventDefault();
		return false;
	}

	function checkResize() {
		canvasPos = canvas.getBoundingClientRect();
		var cw = this.width, ch = this.height;
		if( curW != cw || curH != ch ) {
			curW = cw;
			curH = ch;
			onResize(null);
		}
	}

	function bindElementEvents() {
		element.addEventListener("mousedown", onMouseDown);
		element.addEventListener("mouseup", onMouseUp);
		element.addEventListener("mouseleave", onMouseLeave);
		element.addEventListener("wheel", onMouseWheel);
		element.addEventListener("touchstart", onTouchStart);
		element.addEventListener("touchmove", onTouchMove);
		element.addEventListener("touchend", onTouchEnd);
		element.addEventListener("touchcancel", onTouchEnd);
		element.addEventListener("keydown", onKeyDown);
		element.addEventListener("keyup", onKeyUp);
		element.addEventListener("keypress", onKeyPress);
		element.addEventListener("compositionupdate", onCompositionUpdate);
		element.addEventListener("compositionend", onCompositionEnd);
		element.addEventListener("blur", onElementBlur);
		element.addEventListener("focus", onElementFocused);
		element.addEventListener("pointerdown", onPointerDown);
		element.addEventListener("pointerup", onPointerUp);
		if( element != canvas )
			element.addEventListener("contextmenu", onGlobalContextMenu);
	}

	function unbindElementEvents() {
		element.removeEventListener("mousedown", onMouseDown);
		element.removeEventListener("mouseup", onMouseUp);
		element.removeEventListener("mouseleave", onMouseLeave);
		element.removeEventListener("wheel", onMouseWheel);
		element.removeEventListener("touchstart", onTouchStart);
		element.removeEventListener("touchmove", onTouchMove);
		element.removeEventListener("touchend", onTouchEnd);
		element.removeEventListener("touchcancel", onTouchEnd);
		element.removeEventListener("keydown", onKeyDown);
		element.removeEventListener("keyup", onKeyUp);
		element.removeEventListener("keypress", onKeyPress);
		element.removeEventListener("compositionupdate", onCompositionUpdate);
		element.removeEventListener("compositionend", onCompositionEnd);
		element.removeEventListener("blur", onElementBlur);
		element.removeEventListener("focus", onElementFocused);
		element.removeEventListener("pointerdown", onPointerDown);
		element.removeEventListener("pointerup", onPointerUp);
		element.removeEventListener("contextmenu", onGlobalContextMenu);
	}

	function bindWindowEvents(win : js.html.Window) {
		boundWindow = win;

		// add mousemove on window (track mouse even when outside of component)
		// unless we're having a custom canvas (prevent leaking the listener)
		if( !customCanvas )
			boundWindow.addEventListener("mousemove", onMouseMove);

		if ((boundWindow:Dynamic).ResizeObserver != null) {
			// Modern solution for canvas resize monitoring, supported in most browsers, but not Haxe API.
			observer = js.Syntax.construct((boundWindow:Dynamic).ResizeObserver, function(e) {
				checkResize();
			});
			observer.observe(canvas);
		}

		boundWindow.addEventListener("resize", checkResize);
		boundWindow.document.addEventListener("pointerlockchange", onPointerLockChange);
	}

	function unbindWindowEvents() {
		boundWindow.removeEventListener("resize", checkResize);
		boundWindow.removeEventListener("mousemove", onMouseMove);
		boundWindow.document.removeEventListener("pointerlockchange", onPointerLockChange);
		if (observer != null) {
			observer.disconnect();
			observer = null;
		}
	}

	/**
		Binds the window events to the current window of the canvas, after it moved to another document.
	**/
	function checkCanvasWindow() {
		var win = canvas.ownerDocument.defaultView ?? js.Browser.window;
		if( win == boundWindow )
			return;

		var refocus = textArea != null && boundWindow.document.activeElement == textArea;
		if( textArea != null )
			win.document.body.appendChild(textArea);
		if( element != canvas ) {
			unbindElementEvents();
			element = win;
			bindElementEvents();
		}
		unbindWindowEvents();
		bindWindowEvents(win);

		committedChar = -1;
		if( composing ) {
			composing = false;
			onTextEditing("", -1, -1);
		}
		if( refocus && textArea != null && !textInputStopped )
			focusTextAreaIfAvailable();
		checkResize();
	}

	public function dispose() {
		if( inst == this ) inst = null;
		if( !js.Browser.supported ) return;
		if( textArea != null ) {
			textArea.remove();
			textArea = null;
		}
		unbindElementEvents();
		canvas.removeEventListener("mousemove", onMouseMove);
		canvas.removeEventListener("mousedown", onCanvasMouseDown);
		canvas.removeEventListener("contextmenu", onCanvasContextMenu);
		canvas.removeEventListener("dragover", handleDragAndDropEvent);
		canvas.removeEventListener("drop", handleDragAndDropEvent);
		dropTargets.clear();
		unbindWindowEvents();
	}

	public function setIcon(icon: hxd.BitmapData) : Void {
	}

	public dynamic function onClose() : Bool {
		return true;
	}

	/**
		Called each time the text being composed by an input method changes: `text` is the whole composition, `cursor` the cursor
		(or selection start) in it and `length` the selection length, in code points, -1 when the platform does not give them.
		An empty `text` ends the composition, committed or cancelled; the committed text arrives as `ETextInput` events.
	**/
	public dynamic function onTextEditing( text : String, cursor : Int, length : Int ) : Void {
	}

	public dynamic function onMouseModeChange( from : MouseMode, to : MouseMode ) : Null<MouseMode> {
		return null;
	}

	public function event( e : hxd.Event ) : Void {
		for( et in eventTargets )
			et(e);
	}

	public function addEventTarget( et : Event->Void ) : Void {
		eventTargets.add(et);
	}

	public function removeEventTarget( et : Event->Void ) : Void {
		for( e in eventTargets )
			if( Reflect.compareMethods(e,et) ) {
				eventTargets.remove(e);
				break;
			}
	}

	public function addResizeEvent( f : Void -> Void ) : Void {
		resizeEvents.push(f);
	}

	public function removeResizeEvent( f : Void -> Void ) : Void {
		for( e in resizeEvents )
			if( Reflect.compareMethods(e,f) ) {
				resizeEvents.remove(f);
				break;
			}
	}

	function onResize(e:Dynamic) : Void {
		for( r in resizeEvents )
			r();
	}

	public function resize( width : Int, height : Int ) : Void {
	}

	public function setPosition(x: Int, y: Int) {
	}


	public function addDragAndDropTarget( f : ( event : DropFileEvent ) -> Void ) : Void {
		if( dropTargets.length == 0 ) {
			var element = canvas; // Probably should adhere to `globalEvents`?
			element.addEventListener("dragover", handleDragAndDropEvent);
			element.addEventListener("drop", handleDragAndDropEvent);
		}
		dropTargets.add(f);
	}

	public function removeDragAndDropTarget( f : ( event : DropFileEvent ) -> Void ) : Void {
		for( e in dropTargets )
			if( Reflect.compareMethods(e, f) ) {
				dropTargets.remove(f);
				break;
			}
		if( dropTargets.length == 0 ) {
			var element = canvas; // Probably should adhere to `globalEvents`?
			element.removeEventListener("dragover", handleDragAndDropEvent);
			element.removeEventListener("drop", handleDragAndDropEvent);
		}
	}

	function handleDragAndDropEvent( e : js.html.DragEvent ) {
		e.preventDefault();
		if ( e.type == "dragover" || e.dataTransfer == null || e.dataTransfer.files.length == 0 ) return;
		var ev = new DropFileEvent([
				for ( file in e.dataTransfer.files ) new NativeDroppedFile(file)
			],
			Math.round((e.clientX - canvasPos.left) * getPixelRatio()),
			Math.round((e.clientY - canvasPos.top) * getPixelRatio())
		);
		for( dt in dropTargets ) dt(ev);
	}

	@:deprecated("Use the displayMode property instead")
	public function setFullScreen( v : Bool ) : Void {
		var doc = canvas.ownerDocument;
		var elt : Dynamic = doc.documentElement;
		if( (doc.fullscreenElement == elt) == v )
			return;
		if( v )
			elt.requestFullscreen();
		else
			doc.exitFullscreen();
	}


	public function setCursorPos( x : Int, y : Int, emitEvent : Bool = false ) : Void {
		if ( mouseMode == Absolute ) throw "setCursorPos only allowed in relative mouse modes on this platform.";
		curMouseX = x + canvasPos.left;
		curMouseY = y + canvasPos.top;
		if (emitEvent) event(new hxd.Event(EMove, x, y));
	}

	public function captureMouseEvents(enable: Bool) : Void {
		if (lastPointerId < 0)
			return;
		if (enable) {
			try {
				canvas.setPointerCapture(lastPointerId);
			} catch(e) {};
		} else {
			try {
				canvas.releasePointerCapture(lastPointerId);
			} catch(e) {};
		}
	}

	/**
		Tell the input method where the text being edited is, in window coordinates, so that it places its candidate window next to it.
		`cursor` is the offset of the text cursor from `x`.
		The first call creates the hidden textarea that receives the input method's text; the focus the canvas gets moves on to it from then on,
		unless text input is stopped.
	**/
	public function setTextInputArea( x : Int, y : Int, width : Int, height : Int, cursor : Int = 0 ) : Void {
		if( !js.Browser.supported ) return;
		if( textArea == null ) createTextArea();
		var pos = canvas.getBoundingClientRect();
		var r = getPixelRatio();
		var s = textArea.style;
		s.left = (pos.left + (x + cursor) / r) + "px";
		s.top = (pos.top + y / r) + "px";
		s.width = Math.max(1, (width - cursor) / r) + "px";
		s.height = s.fontSize = s.lineHeight = Math.max(1, height / r) + "px";
		if( textInputStopped ) return;
		var doc = boundWindow.document;
		var active = doc.activeElement;
		if( active == canvas || (element != canvas && (active == null || active == doc.body)) )
			focusTextArea();
	}

	/**
		Turn text input on: creates the hidden textarea if it does not exist yet and gives it the focus, unless another element of the page has it.
		A virtual keyboard opens only for a focus given during a user gesture: call this from the input event that enters the text field.
	**/
	public function startTextInput() : Void {
		if( !js.Browser.supported ) return;
		textInputStopped = false;
		if( textArea == null ) createTextArea();
		focusTextAreaIfAvailable();
	}

	/**
		Turn text input off when the game leaves its text field: no `ETextInput` and no composition until `startTextInput`, key events keep coming.
		The hidden textarea gives up the focus, which closes a virtual keyboard. Text input is on until this is called.
	**/
	public function stopTextInput() : Void {
		if( !js.Browser.supported ) return;
		textInputStopped = true;
		if( textArea != null && boundWindow.document.activeElement == textArea ) {
			if( element != canvas )
				textArea.blur();
			else
				(cast canvas : Dynamic).focus({ preventScroll : true });
		}
		// a composition the browser did not end with the focus, or one in a page's own input
		if( composing ) {
			composing = false;
			onTextEditing("", -1, -1);
		}
	}

	function createTextArea() {
		var doc = boundWindow.document;
		var ta = textArea = doc.createTextAreaElement();
		for( a in ["autocomplete", "autocorrect", "autocapitalize"] )
			ta.setAttribute(a, "off");
		ta.setAttribute("aria-hidden", "true");
		ta.spellcheck = false;
		ta.tabIndex = -1;
		var s = ta.style;
		s.position = "fixed";
		s.opacity = "0";
		s.pointerEvents = "none";
		s.border = s.padding = s.margin = "0";
		s.outline = s.resize = "none";
		s.overflow = "hidden";
		s.whiteSpace = "pre";
		s.background = s.color = "transparent";
		doc.body.appendChild(ta);
		// under globalEvents these bubble to the window, which handles them already
		if( element == canvas ) {
			ta.addEventListener("keydown", onKeyDown);
			ta.addEventListener("keyup", onKeyUp);
			ta.addEventListener("keypress", onKeyPress);
			ta.addEventListener("compositionupdate", onCompositionUpdate);
			ta.addEventListener("compositionend", onCompositionEnd);
			ta.addEventListener("blur", onElementFocus.bind(false));
			ta.addEventListener("focus", onElementFocus.bind(true));
		}
		// the key already gave its ETextInput: keep it out of the textarea, or it comes again as input
		ta.addEventListener("keypress", function(e:js.html.KeyboardEvent) if( e.charCode != committedChar ) e.preventDefault());
		ta.addEventListener("input", onTextAreaInput);
	}

	function focusTextAreaIfAvailable() {
		var doc = boundWindow.document;
		var active = doc.activeElement;
		if( active == null || active == doc.body || active == canvas )
			focusTextArea();
	}

	function focusTextArea() {
		(cast textArea : Dynamic).focus({ preventScroll : true });
	}

	public function setCurrent() {
		inst = this;
	}

	static var inst : Window = null;
	public static function getInstance() : Window {
		if( inst == null ) inst = new Window();
		return inst;
	}

	function getPixelRatio() {
		return useScreenPixels ? Math.min(boundWindow.devicePixelRatio, maxPixelRatio) : 1;
	}

	function get_x() : Int {
		return Math.round(canvasPos.left);
	}

	function get_y() : Int {
		return Math.round(canvasPos.top);
	}

	function get_width() {
		return Math.round(canvasPos.width * getPixelRatio());
	}

	function get_height() {
		return Math.round(canvasPos.height * getPixelRatio());
	}

	function get_mouseX() {
		return Math.round((curMouseX - canvasPos.left) * getPixelRatio());
	}

	function get_mouseY() {
		return Math.round((curMouseY - canvasPos.top) * getPixelRatio());
	}

	function get_mouseLock() : Bool {
		return switch (mouseMode) { case AbsoluteUnbound(_): true; default: false; };
	}

	function set_mouseLock(v:Bool) : Bool {
		return set_mouseMode(v ? AbsoluteUnbound(true) : Absolute).equals(AbsoluteUnbound(true));
	}

	function get_mouseClip() : Bool {
		return false;
	}

	function set_mouseClip( v : Bool ) : Bool {
		if ( v ) throw "Can't clip cursor on this platform.";
		return false;
	}

	function set_mouseMode( v : MouseMode ) : MouseMode {
		if ( v.equals(mouseMode) ) return v;

		var forced = onMouseModeChange(mouseMode, v);
		if (forced != null) v = forced;
		var target = this.pointerLockTarget = canvas != null ? canvas : Browser.window.document.documentElement;

		if ( v == Absolute ) {
			if ( target.ownerDocument.pointerLockElement == target ) target.ownerDocument.exitPointerLock();
		} else if ( canLockMouse ) {
			if ( target.ownerDocument.pointerLockElement != target ) requestPointerLock(target);
		}
		return mouseMode = v;
	}

	function requestPointerLock( target : js.html.Element ) {
		// Chromium returns a Promise that rejects when locking is refused (e.g. relocking too soon after an exit)
		var p : js.lib.Promise<Dynamic> = (cast target).requestPointerLock();
		if ( p != null ) p.catchError(e -> if ( e?.name != "NotAllowedError" ) js.Browser.console.warn(e));
	}

	function get_vsync() : Bool return true;

	function set_vsync( b : Bool ) : Bool {
		if( !b ) throw "Can't disable vsync on this platform";
		return true;
	}

	function onPointerLockChange( e : js.html.Event ) {
		if ( mouseMode != Absolute && pointerLockTarget.ownerDocument.pointerLockElement != pointerLockTarget ) {
			// Firefox: Do not instantly re-lock the mouse if user altered mouseMode via `onMouseMouseChange` back into relative.
			canLockMouse = false;
			// User cancelled out of the pointer lock by pressing escape or by other means: Switch to Absolute mode
			mouseMode = Absolute;
			canLockMouse = true;
		}
	}

	function onMouseDown(e:js.html.MouseEvent) {
		if ( mouseMode == Absolute ) {
			if ( e.clientX != curMouseX || e.clientY != curMouseY ) onMouseMove(e);
		} else {
			// If we attempted to enter locked mode when browser didn't let us - try to enter locked mode on user click.
			if ( pointerLockTarget.ownerDocument.pointerLockElement != pointerLockTarget ) {
				requestPointerLock(pointerLockTarget);
				if (discardMouseCaptureEvent) {
					// Avoid stray ERelease due to discarded EPush event.
					discardMouseUp = e.button;
					return;
				}
			}
			if ( e.movementX != 0 || e.movementY != 0 ) onMouseMove(e);
		}
		var ev = new Event(EPush, mouseX, mouseY);
		ev.button = switch( e.button ) {
			case 1: 2;
			case 2: 1;
			case x: x;
		};
		event(ev);
	}

	function onMouseUp(e:js.html.MouseEvent) {
		if ( discardMouseUp == e.button ) {
			discardMouseUp = -1;
			return;
		}
		if ( mouseMode == Absolute ? (e.clientX != curMouseX || e.clientY != curMouseY) : (e.movementX != 0 || e.movementY != 0) ) {
			onMouseMove(e);
		}
		var ev = new Event(ERelease, mouseX, mouseY);
		ev.button = switch( e.button ) {
			case 1: 2;
			case 2: 1;
			case x: x;
		};
		event(ev);
	}

	function onMouseLeave(e:js.html.MouseEvent) {
		var ev = new Event(EReleaseOutside, mouseX, mouseY);
		ev.button = switch( e.button ) {
			case 1: 2;
			case 2: 1;
			case x: x;
		};
		event(ev);
	}

	function onMouseMove(e:js.html.MouseEvent) {
		switch (mouseMode) {
			case Absolute:
				curMouseX = e.clientX;
				curMouseY = e.clientY;
				event(new Event(EMove, mouseX, mouseY));
			case Relative(callback, _):
				if (pointerLockTarget.ownerDocument.pointerLockElement != pointerLockTarget) return;
				var ev = new Event(EMove, e.movementX, e.movementY);
				callback(ev);
				if (!ev.cancel && ev.propagate) {
					ev.cancel = false;
					ev.propagate = false;
					ev.relX = curMouseX;
					ev.relY = curMouseY;
					event(ev);
				}
			case AbsoluteUnbound(_):
				if (pointerLockTarget.ownerDocument.pointerLockElement != pointerLockTarget) return;
				curMouseX += e.movementX;
				curMouseY += e.movementY;
				event(new Event(EMove, mouseX, mouseY));
		}
	}

	function onMouseWheel(e:js.html.WheelEvent) {
		e.preventDefault();
		var ev = new Event(EWheel, mouseX, mouseY);
		ev.wheelDelta = e.deltaY / 120; // browser specific?
		event(ev);
	}

	function onTouchStart(e:js.html.TouchEvent) {
		e.preventDefault();
		var x, y, ev;
		for (touch in e.changedTouches) {
			x = Math.round((touch.clientX - canvasPos.left) * getPixelRatio());
			y = Math.round((touch.clientY - canvasPos.top) * getPixelRatio());
			ev = new Event(EPush, x, y);
			ev.touchId = touch.identifier;
			event(ev);
		}
	}

	function onTouchMove(e:js.html.TouchEvent) {
		e.preventDefault();
		var x, y, ev;
		for (touch in e.changedTouches) {
			x = Math.round((touch.clientX - canvasPos.left) * getPixelRatio());
			y = Math.round((touch.clientY - canvasPos.top) * getPixelRatio());
			ev = new Event(EMove, x, y);
			ev.touchId = touch.identifier;
			event(ev);
		}
	}

	function onTouchEnd(e:js.html.TouchEvent) {
		e.preventDefault();
		var x, y, ev;
		for (touch in e.changedTouches) {
			x = Math.round((touch.clientX - canvasPos.left) * getPixelRatio());
			y = Math.round((touch.clientY - canvasPos.top) * getPixelRatio());
			ev = new Event(ERelease, x, y);
			ev.touchId = touch.identifier;
			event(ev);
		}
	}

	function onKeyUp(e:js.html.KeyboardEvent) {
		committedChar = -1;
		var ev = new Event(EKeyUp, mouseX, mouseY);
		ev.keyCode = e.keyCode;
		event(ev);
		if( !propagateKeyEvents ) {
			e.preventDefault();
			e.stopPropagation();
		}
	}

	function onKeyDown(e:js.html.KeyboardEvent) {
		var ev = new Event(EKeyDown, mouseX, mouseY);
		ev.keyCode = e.keyCode;
		event(ev);
		if( !propagateKeyEvents ) {
			switch ev.keyCode {
				case 37, 38, 39, 40, // Arrows
					33, 34, // Page up/down
					35, 36, // Home/end
					8, // Backspace
					9, // Tab
					16, // Shift
					17 : // Ctrl
						e.preventDefault();
				case _ :
			}
			e.stopPropagation();
		}
	}

	function onKeyPress(e:js.html.KeyboardEvent) {
		if( e.charCode == committedChar )
			return;
		if( !textInputStopped ) {
			var ev = new Event(ETextInput, mouseX, mouseY);
			ev.charCode = e.charCode;
			event(ev);
		}
		if( !propagateKeyEvents ) {
			e.preventDefault();
			e.stopPropagation();
		}
	}

	// composition events only come from an editable element that has the focus: the textarea, or a page's own under globalEvents
	function onCompositionUpdate(e:js.html.CompositionEvent) {
		if( textInputStopped ) return;
		composing = true;
		onTextEditing(e.data == null ? "" : e.data, -1, -1);
	}

	function onCompositionEnd(e:js.html.CompositionEvent) {
		if( composing || !textInputStopped )
			onTextEditing("", -1, -1);
		composing = false;
		// a browser commits the textarea's composition when stopTextInput takes the focus away
		if( e.data != null && (!textInputStopped || e.target == textArea) )
			for( ev in Event.textInputs(e.data, mouseX, mouseY) ) {
				event(ev);
				committedChar = ev.charCode;
			}
		if( textArea != null && e.target == textArea )
			textArea.value = "";
	}

	// text that comes without a key press or a composition: a touch keyboard, dictation
	function onTextAreaInput(e:js.html.InputEvent) {
		if( e.isComposing ) return;
		var e : Dynamic = e;
		if( e.inputType == "insertText" && e.data != null )
			for( ev in Event.textInputs(e.data, mouseX, mouseY) )
				event(ev);
		textArea.value = "";
	}

	function onElementBlur( e : js.html.FocusEvent ) {
		onElementFocus(false, e);
	}

	function onElementFocused( e : js.html.FocusEvent ) {
		onElementFocus(true, e);
	}

	// the focus passing between the canvas and the textarea is not the window's
	function onElementFocus(b: Bool, e: js.html.FocusEvent) {
		if( b && textArea != null && !textInputStopped && e.target == canvas )
			focusTextArea();
		var other = e.relatedTarget;
		if( other != null && (other == canvas || other == textArea) )
			return;
		onFocus(b);
	}

	function onFocus(b: Bool) {
		event(new Event(b ? EFocus : EFocusLost));
		focused = b;
	}

	function onPointerDown(e:js.html.PointerEvent) {
		lastPointerId = e.pointerId;
	}

	function onPointerUp(e:js.html.PointerEvent) {
		lastPointerId = -1;
	}

	function get_isFocused() : Bool return focused;

	function get_displayMode() : DisplayMode {
		var doc = canvas.ownerDocument;
		if ( doc.fullscreenElement != null) {
			return Borderless;
		}

		return Windowed;
	}

	function set_displayMode( m : DisplayMode ) : DisplayMode {
		if( !js.Browser.supported )
			return m;
		var doc = canvas.ownerDocument;
		var elt : Dynamic = doc.documentElement;
		var fullscreen = m != Windowed;
		if( (doc.fullscreenElement == elt) == fullscreen )
			return Windowed;
		if( m != Windowed )
			elt.requestFullscreen();
		else
			doc.exitFullscreen();

		return m;
	}

	function get_title() : String {
		return canvas.ownerDocument.title;
	}
	function set_title( t : String ) : String {
		return canvas.ownerDocument.title = t;
	}
}
