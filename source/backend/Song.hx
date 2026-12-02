package backend;

import haxe.Json;
import lime.utils.Assets;

import backend.Section;

// NOVO: strumline extra (alem das 2 padrao)
typedef ExtraStrumLine =
{
	var chars:Array<String>; // personagens que cantam nessa strumline
	var player:Bool; // true = voce joga, false = oponente (CPU)
	@:optional var tag:String; // nome usado no Lua/HScript
	@:optional var hideNotes:Bool; // true = notas dessa linha começam invisíveis
}

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	var speed:Float;

	var player1:String;
	var player2:String;
	var gfVersion:String;
	var stage:String;

	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;
	
	@:optional var disableNoteRGB:Bool;

	@:optional var arrowSkin:String;
	@:optional var splashSkin:String;

	// NOVO: lista de strumlines extras (noteData 8-11 = extra 1, 12-15 = extra 2...)
	@:optional var extraLines:Array<ExtraStrumLine>;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var arrowSkin:String;
	public var splashSkin:String;
	public var gameOverChar:String;
	public var gameOverSound:String;
	public var gameOverLoop:String;
	public var gameOverEnd:String;
	public var disableNoteRGB:Bool = false;
	public var speed:Float = 1;
	public var stage:String;
	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var gfVersion:String = 'gf';
	public var extraLines:Array<ExtraStrumLine> = []; // NOVO

	private static function onLoadJson(songJson:Dynamic) // Convert old charts to newest format
	{
		// NOVO: garante que extraLines nunca seja null
		if(songJson.extraLines == null)
			songJson.extraLines = [];

		if(songJson.gfVersion == null)
		{
			songJson.gfVersion = songJson.player3;
			songJson.player3 = null;
		}

		if(songJson.events == null)
		{
			songJson.events = [];
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];

				var i:Int = 0;
				var notes:Array<Dynamic> = sec.sectionNotes;
				var len:Int = notes.length;
				while(i < len)
				{
					var note:Array<Dynamic> = notes[i];
					if(note[1] < 0)
					{
						songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
						notes.remove(note);
						len = notes.length;
					}
					else i++;
				}
			}
		}
	}

	public function new(song, notes, bpm)
	{
		this.song = song;
		this.notes = notes;
		this.bpm = bpm;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		var rawJson = null;
		
		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		#if MODS_ALLOWED
		var moddyFile:String = Paths.modsJson(formattedFolder + '/' + formattedSong);
		if(FileSystem.exists(moddyFile)) {
			rawJson = File.getContent(moddyFile).trim();
		}
		#end
        if(rawJson == null) {
			var path:String = Paths.json(formattedFolder + '/' + formattedSong);

			#if sys
			if(FileSystem.exists(path))
				rawJson = File.getContent(path).trim();
			else
			#end
			if(Assets.exists(path))
				rawJson = Assets.getText(path).trim();
		}
		
		// Fallback Codename Engine: procura em mods/songs/<musica>/charts/<dificuldade ou variante/dificuldade>.json
		if (rawJson == null) {
			var cleanInput:String = jsonInput.toLowerCase().trim();
			var diffPart:String = cleanInput;
			// Só remove o prefixo da música se NÃO tiver barra de variante (ex: erect/hard)
			if (cleanInput.indexOf('/') == -1 && cleanInput.startsWith(formattedFolder + "-")) {
				diffPart = cleanInput.substr(formattedFolder.length + 1);
			}

			#if MODS_ALLOWED
			var codenameModChart:String = Paths.mods('songs/$formattedFolder/charts/$diffPart.json');
			if (FileSystem.exists(codenameModChart)) {
				rawJson = File.getContent(codenameModChart).trim();
			}
			#end

			if (rawJson == null) {
				var codenameBaseChart:String = 'assets/songs/$formattedFolder/charts/$diffPart.json';
				#if sys
				if (FileSystem.exists(codenameBaseChart))
					rawJson = File.getContent(codenameBaseChart).trim();
				#else
				if (Assets.exists(codenameBaseChart))
					rawJson = Assets.getText(codenameBaseChart).trim();
				#end
			}
		}

		while (!rawJson.endsWith("}"))
		{
			rawJson = rawJson.substr(0, rawJson.length - 1);
			// LOL GOING THROUGH THE BULLSHIT TO CLEAN IDK WHATS STRANGE
		}

	    var songJson:Dynamic = parseJSONshit(rawJson, formattedFolder, jsonInput);
		if(jsonInput != 'events') StageData.loadDirectory(songJson);
		onLoadJson(songJson);
		return songJson;
	}

    public static function parseJSONshit(rawJson:String, ?folder:String = null, ?jsonInput:String = null):SwagSong
	{
		var parsed:Dynamic = Json.parse(rawJson);

		if (parsed.codenameChart == true || parsed.strumLines != null)
		{
			var variant:String = null;
			if (jsonInput != null && jsonInput.indexOf('/') > -1) {
				variant = jsonInput.split('/')[0];
			}
			return convertCodenameChart(parsed, folder, variant);
		}

		return cast parsed.song;
	}
}
