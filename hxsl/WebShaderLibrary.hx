package hxsl;

import hxsl.Ast;
import hxsl.RuntimeShader;

enum abstract WebShaderProfile(Int) to Int {
	var ES100 = 100;
	var ES300 = 300;
}

#if (eval || heaps_webgl_prelinked)
private typedef PackedGlobal = {
	var path : String;
	var pos : Int;
}

private typedef PackedParam = {
	var name : String;
	var pos : Int;
	var instance : Int;
	var index : Int;
	var global : Null<String>;
}

private typedef PackedStage = {
	var layout : String;
	var inputs : Array<String>;
	var globals : Array<PackedGlobal>;
	var params : Array<PackedParam>;
	var textures : Array<PackedParam>;
	var buffers : Array<PackedParam>;
	var globalsSize : Int;
	var paramsSize : Int;
	var texturesCount : Int;
}

private typedef PackedProgram = {
	var profile : WebShaderProfile;
	var signature : String;
	var vertex : String;
	var fragment : String;
}

private typedef PackedVariant = {
	var key : String;
	var program : Int;
	var programSignature : String;
	var mode : Int;
	var vertex : PackedStage;
	var fragment : PackedStage;
}

private typedef PackedLibrary = {
	var version : Int;
	var programs : Array<PackedProgram>;
	var variants : Array<PackedVariant>;
}
#end

/**
	Prelinked shader variants for `-D heaps_webgl_prelinked` on JavaScript.
	Decode the exporter's library and assign it to the active WebGL driver's
	`webShaderLibrary` before rendering. Build without the define for projects
	whose shader stacks or specializations are open-ended.
**/
@:access(hxsl.Shader)
@:access(hxsl.SharedShader)
class WebShaderLibrary {
	#if (eval || heaps_webgl_prelinked)
	static inline var VERSION = 1;

	var variants : Map<String,RuntimeShader> = new Map();
	var programs : Map<Int,Array<RuntimeShader>> = new Map();

	/** Load library data produced with the application's shader sources and engine version. **/
	public static function load( data : String ) : WebShaderLibrary {
		var packed : PackedLibrary = haxe.Json.parse(data);
		if( packed == null || packed.version != VERSION || packed.programs == null || packed.variants == null )
			throw "Invalid or incompatible WebGL shader library";
		return new WebShaderLibrary(packed);
	}

	function new( packed : PackedLibrary ) {
		var representatives = new Map<Int,RuntimeShader>();
		for( v in packed.variants ) {
			var p = packed.programs[v.program];
			var key : Array<Dynamic> = haxe.Json.parse(v.key);
			if( p == null || p.signature == null || v.programSignature != p.signature || variants.exists(v.key)
				|| (p.profile != ES100 && p.profile != ES300) || key == null || key.length != 3 || key[0] != p.profile || key[1] != v.mode )
				throw "Invalid WebGL shader library variant " + v.key;
			var r = new RuntimeShader();
			r.signature = p.signature;
			r.mode = std.Type.createEnumIndex(LinkMode, v.mode);
			r.globals = new Map();
			r.vertex = decodeStage(r, Vertex, p.vertex, v.vertex);
			r.fragment = decodeStage(r, Fragment, p.fragment, v.fragment);
			var sameProgram = representatives.get(v.program);
			if( sameProgram != null ) {
				r.id = sameProgram.id;
			} else {
				representatives.set(v.program, r);
				var list = programs.get(p.profile);
				if( list == null ) programs.set(p.profile, list = []);
				list.push(r);
			}
			variants.set(v.key, r);
		}
	}

	static function decodeStage( program : RuntimeShader, kind : FunctionKind, code : String, stored : PackedStage ) {
		var stage = new RuntimeShaderData();
		stage.kind = kind;
		stage.code = code;
		stage.data = new Serializer().unserialize(stored.layout);
		stage.glInputNames = new Map();
		for( i => name in stored.inputs )
			stage.glInputNames.set(stage.data.vars[i].id, name);

		// The serialized variable list carries input declarations followed by binding types.
		var typeIndex = stored.inputs.length;
		var globals = [for( g in stored.globals ) {
			var alloc = new AllocGlobal(g.pos, g.path, stage.data.vars[typeIndex++].type);
			program.globals.set(alloc.gid, true);
			alloc;
		}];
		for( i in 1...globals.length )
			globals[i - 1].next = globals[i];
		stage.globals = globals[0];

		function decodeParams( params : Array<PackedParam> ) {
			var paramsAlloc : Array<AllocParam> = [];
			for( p in params ) {
				var param = new AllocParam(p.name, p.pos, p.instance, p.index, stage.data.vars[typeIndex++].type);
				if( p.global != null ) {
					param.perObjectGlobal = new AllocGlobal(-1, p.global, param.type);
					program.globals.set(param.perObjectGlobal.gid, true);
				}
				paramsAlloc.push(param);
			}
			for( i in 1...paramsAlloc.length )
				paramsAlloc[i - 1].next = paramsAlloc[i];
			return paramsAlloc[0];
		}

		stage.params = decodeParams(stored.params);
		stage.textures = decodeParams(stored.textures);
		stage.buffers = decodeParams(stored.buffers);
		stage.data.vars.resize(stored.inputs.length);
		stage.globalsSize = stored.globalsSize;
		stage.paramsSize = stored.paramsSize;
		stage.texturesCount = stored.texturesCount;
		stage.bufferCount = stored.buffers.length;
		stage.hasBindless = false;
		stage.globalsTexHandleCount = stage.globalsBufHandleCount = 0;
		stage.paramsTexHandleCount = stage.paramsBufHandleCount = 0;
		return stage;
	}

	static function makeKey( profile : WebShaderProfile, shaders : ShaderList, mode : LinkMode ) {
		var stack : Array<Array<Dynamic>> = [
			for( s in shaders ) {
				var identity = s.shader.getWebKey();
				var name = StringTools.startsWith(identity, "output:") ? "output" : s.shader.data.name;
				[name, identity, s.priority, s.constBits];
			}
		];
		return haxe.Json.stringify(([profile, std.Type.enumIndex(mode), stack] : Array<Dynamic>));
	}

	/** Resolve a stack after applying its constants and prepending the output shader. **/
	public function resolve( profile : WebShaderProfile, shaders : ShaderList, mode : LinkMode ) : RuntimeShader {
		var key = makeKey(profile, shaders, mode);
		var r = variants.get(key);
		if( r == null )
			throw "Undeclared WebGL shader variant (profile, link mode, stack [name, source, priority, constants]): " + key;
		if( r.spec == null ) {
			var order = [for( s in shaders ) { instance : new ShaderInstanceDesc(s.shader, s.constBits), priority : s.priority }];
			r.spec = { signature : key, instances : [for( s in order ) s.instance] };
			haxe.ds.ArraySort.sort(order, (a, b) -> a.priority - b.priority);
			for( i => s in order ) s.instance.index = i;
		}
		return r;
	}

	/** Iterate one runtime shader per driver program for the given context profile. **/
	public function getPrograms( profile : WebShaderProfile ) : Iterator<RuntimeShader> {
		var list = programs.get(profile);
		if( list == null ) throw "No prelinked WebGL shader programs for GLSL ES " + profile;
		return list.iterator();
	}
	#end
}

#if (eval || (sys && heaps_webgl_prelinked))
/**
	Offline exporter for explicit WebGL shader declarations. Available on `eval`
	by default and on HashLink (compiled `sys` builds) with `-D heaps_webgl_prelinked`.
	Supply representative shader instances and globals with the specialization
	constants set as at draw time. Uniform values need no declarations. Add each
	reachable combination, including late scenes, particle state and fullscreen
	filter passes.
**/
@:access(hxsl.Cache)
@:access(hxsl.WebShaderLibrary)
class WebShaderLibraryBuilder {
	var cache = new Cache();
	var variants : Map<String,{ variant : PackedVariant, program : PackedProgram, programKey : String }> = new Map();

	public function new() {
	}

	/** Declare a 2D or fullscreen stack in the list order used for rendering. **/
	public function add( profile : WebShaderProfile, globals : Globals, shaders : ShaderList, ?outputs : Array<Output>, ?vertexOutput : String,
			mode : LinkMode = Default ) {
		if( mode == Compute || (profile != ES100 && profile != ES300) )
			throw "Unsupported WebGL prelinked shader mode or profile";
		globals.resetChannels();
		for( s in shaders ) s.updateConstants(globals);
		var output = cache.getLinkShader(outputs ?? [Value("output.color")], vertexOutput);
		var stack = new ShaderList(output, shaders);
		var key = WebShaderLibrary.makeKey(profile, stack, mode);
		if( variants.exists(key) ) return;

		var r = cache.compileShaderStack(stack, mode, profile == ES100);
		if( r.hasBindless() ) throw "Bindless shaders are unavailable in WebGL: " + key;
		var out = new GlslOut();
		out.version = profile;
		out.glES = profile == ES100 ? 1 : 3;
		var vertex = out.run(r.vertex.data);
		var fragment = out.run(r.fragment.data);
		var v = packStage(r.vertex, out.varNames);
		var f = packStage(r.fragment, out.varNames);
		var programKey = haxe.Json.stringify(([profile, vertex, fragment, v.driverLayout, f.driverLayout] : Array<Dynamic>));
		var signature = haxe.crypto.Sha256.encode(programKey);
		variants.set(key, {
			variant : { key : key, program : -1, programSignature : signature, mode : std.Type.enumIndex(mode), vertex : v.stage, fragment : f.stage },
			program : { profile : profile, signature : signature, vertex : vertex, fragment : fragment },
			programKey : programKey,
		});
	}

	/** Declare a retained 2D stack with the base shader state used at the draw. **/
	public function add2D( profile : WebShaderProfile, globals : Globals, shaders : ShaderList, isRelative = false, hasUVPos = false,
			killAlpha = false, pixelAlign = false, ?outputs : Array<Output>, ?vertexOutput : String ) {
		var base = new h3d.shader.Base2d();
		base.setPriority(100);
		base.isRelative = isRelative;
		base.hasUVPos = hasUVPos;
		base.killAlpha = killAlpha;
		base.pixelAlign = pixelAlign;
		add(profile, globals, new ShaderList(base, shaders), outputs, vertexOutput);
	}

	/** Emit deterministic library data suitable for storing alongside the browser bundle. **/
	public function save() : String {
		var packed : PackedLibrary = { version : WebShaderLibrary.VERSION, programs : [], variants : [] };
		var indexes = new Map<String,Int>();
		var keys = [for( key in variants.keys() ) key];
		keys.sort(Reflect.compare);
		for( key in keys ) {
			var entry = variants.get(key);
			var index = indexes.get(entry.programKey);
			if( index == null ) {
				index = packed.programs.length;
				indexes.set(entry.programKey, index);
				packed.programs.push(entry.program);
			}
			entry.variant.program = index;
			packed.variants.push(entry.variant);
		}
		return haxe.Json.stringify(packed);
	}

	static function packStage( stage : RuntimeShaderData, glNames : Map<Int,String> ) {
		var vars = [for( v in stage.data.vars ) if( v.kind == Input ) v];
		var inputs = [for( v in vars ) glNames.get(v.id) ?? v.name];
		var inputLayout = [for( i => v in vars ) {
			var divisor = 0;
			if( v.qualifiers != null )
				for( q in v.qualifiers )
					switch( q ) { case PerInstance(n): divisor = n; default: }
			([v.name, inputs[i], Tools.toString(v.type), divisor] : Array<Dynamic>);
		}];

		function addType( type : Ast.Type ) {
			vars.push({ id : -1 - vars.length, name : "", kind : Local, type : type });
		}

		var globals : Array<PackedGlobal> = [];
		var g = stage.globals;
		while( g != null ) {
			addType(g.type);
			globals.push({ path : g.path, pos : g.pos });
			g = g.next;
		}

		function packParams( p : AllocParam ) {
			var params : Array<PackedParam> = [];
			while( p != null ) {
				addType(p.type);
				params.push({ name : p.name, pos : p.pos, instance : p.instance, index : p.index,
					global : p.perObjectGlobal == null ? null : p.perObjectGlobal.path });
				p = p.next;
			}
			return params;
		}

		var params = packParams(stage.params);
		var textures = packParams(stage.textures);
		var buffers = packParams(stage.buffers);
		var samplerLayout = [];
		var t = stage.textures;
		while( t != null ) {
			switch( t.type ) {
			case TChannel(_):
				samplerLayout.push("Sampler2D");
			case TArray(type, SConst(n)):
				for( _ in 0...n ) samplerLayout.push(Tools.toString(type));
			default:
				samplerLayout.push(Tools.toString(t.type));
			}
			t = t.next;
		}
		var bufferLayout = [];
		var b = stage.buffers;
		while( b != null ) {
			switch( b.type ) {
			case TBuffer(_, _, Uniform): bufferLayout.push("Uniform");
			default: throw "Unsupported WebGL shader buffer " + b.name;
			}
			b = b.next;
		}
		var data : PackedStage = {
			layout : new Serializer().serialize({ name : stage.data.name, vars : vars, funs : [] }),
			inputs : inputs, globals : globals, params : params, textures : textures, buffers : buffers,
			globalsSize : stage.globalsSize, paramsSize : stage.paramsSize, texturesCount : stage.texturesCount,
		};
		return {
			stage : data,
			driverLayout : ([stage.globalsSize, stage.paramsSize, inputLayout, samplerLayout, bufferLayout] : Array<Dynamic>),
		};
	}
}
#end
