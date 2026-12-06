// Run from the repository root: haxe -cp . -cp tests -lib format --run LocalFileSystemPathTest
import hxd.fs.LocalFileSystem;
import sys.FileSystem;
import sys.io.File;

class LocalFileSystemPathTest {
	static function main() {
		var absolute = new LocalFileSystem(Sys.getCwd(), null);
		if( !absolute.exists("tests/LocalFileSystemPathTest.hx") )
			throw "The absolute root should resolve files from the working directory";
		absolute.dispose();

		var relative = new LocalFileSystem(".", null);
		if( !relative.exists("LocalFileSystemPathTest.hx") )
			throw "The relative root should resolve files from the main module directory";
		relative.dispose();

		if( Sys.systemName() != "Windows" )
			testLiteralBackslash();
	}

	static function testLiteralBackslash() {
		var temp = Sys.getEnv("TMPDIR");
		var parent = FileSystem.fullPath(temp == null || temp == "" ? "/tmp" : temp);
		var fixture = parent + "/heaps-local-filesystem-" + Std.random(0x40000000);
		var literal = fixture + "/a\\b";
		var nested = fixture + "/a/b";
		if( Sys.command("mkdir", [fixture]) != 0 || Sys.command("mkdir", [literal]) != 0 )
			throw "Could not create the POSIX directory fixture";
		FileSystem.createDirectory(nested);
		File.saveContent(literal + "/probe.txt", "literal backslash");
		File.saveContent(nested + "/probe.txt", "nested directory");

		function cleanup() {
			for( dir in [literal, nested] ) {
				FileSystem.deleteFile(dir + "/probe.txt");
				FileSystem.deleteDirectory(dir);
			}
			FileSystem.deleteDirectory(fixture + "/a");
			FileSystem.deleteDirectory(fixture);
		}

		var actual = try {
			var fs = new LocalFileSystem(literal, null);
			var value = fs.get("probe.txt").getText();
			fs.dispose();
			value;
		} catch( e : Dynamic ) {
			cleanup();
			throw e;
		}
		cleanup();

		if( actual != "literal backslash" )
			throw "A backslash in a POSIX root should be treated as part of the directory name";
	}
}
