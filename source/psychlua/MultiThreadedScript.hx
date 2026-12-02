package psychlua;

import flixel.util.FlxDestroyUtil.IFlxDestroyable;
#if sys
import sys.thread.Thread;
#end

class MultiThreadedScript implements IFlxDestroyable
{
	public var script:HScript;
	public var returnValue:Dynamic = null;
	public var callEnded:Bool = true;

	public function new(path:String, ?parentScript:HScript)
	{
		var fullPath:String = Paths.getPath(path, TEXT, null, true);
		#if MODS_ALLOWED
		if (sys.FileSystem.exists(Paths.modFolders(path)))
			fullPath = Paths.modFolders(path);
		#end

		script = new HScript(parentScript, fullPath);
		script.load();
	}

	/**
	 * Executa uma função do script em segundo plano (outra Thread) sem travar o FPS!
	 */
	public function call(func:String, ?args:Array<Dynamic>):Void
	{
		if (script == null) return;
		if (args == null) args = [];

		#if sys
		callEnded = false;
		Thread.create(() -> {
			try {
				var res = script.call(func, args);
				returnValue = res != null ? res.returnValue : null;
			} catch (e:Dynamic) {
				trace('[MultiThreadedScript Error]: $e');
			}
			callEnded = true;
		});
		#else
		var res = script.call(func, args);
		returnValue = res != null ? res.returnValue : null;
		callEnded = true;
		#end
	}

	public function set(variable:String, value:Dynamic):Void
	{
		if (script != null) script.set(variable, value);
	}

	public function get(variable:String):Dynamic
	{
		return script != null ? script.get(variable) : null;
	}

	public function destroy():Void
	{
		if (script != null)
		{
			script.call('onDestroy');
			script.destroy();
			script = null;
		}
	}
}
