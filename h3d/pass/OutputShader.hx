package h3d.pass;

class OutputShader {

	var shaderCache : hxsl.Cache;
	var currentOutput : hxsl.ShaderList;

	public function new(?output:Array<hxsl.Output>) {
		shaderCache = hxsl.Cache.get();
		currentOutput = new hxsl.ShaderList(null);
		setOutput(output);
	}

	public function setOutput( ?output : Array<hxsl.Output>, ?vertexOutputName ) {
		if( output == null ) output = [Value("output.color")];
		currentOutput.s = shaderCache.getLinkShader(output,vertexOutputName);
	}

	public function compileShaders( globals : hxsl.Globals, shaders : hxsl.ShaderList, mode : hxsl.RuntimeShader.LinkMode = Default ) {
		globals.resetChannels();
		for( s in shaders ) s.updateConstants(globals);
		currentOutput.next = shaders;
		var s;
		try {
			#if (js && heaps_webgl_prelinked && !macro)
			var driver = Std.downcast(h3d.Engine.getCurrent().driver, h3d.impl.GlDriver);
			if( driver == null || driver.webShaderLibrary == null )
				throw "Install the prelinked WebGL shader library before drawing";
			s = driver.webShaderLibrary.resolve(driver.getWebShaderProfile(), currentOutput, mode);
			#else
			s = shaderCache.link(currentOutput, mode);
			#end
		} catch( e : Dynamic ) {
			currentOutput.next = null;
			throw e;
		}
		currentOutput.next = null;
		return s;
	}

}
