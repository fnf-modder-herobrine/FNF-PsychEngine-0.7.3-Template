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
				rawJson = Assets.getText(Paths.json(formattedFolder + '/' + formattedSong)).trim();
		}

		while (!rawJson.endsWith("}"))
		{
			rawJson = rawJson.substr(0, rawJson.length - 1);
			// LOL GOING THROUGH THE BULLSHIT TO CLEAN IDK WHATS STRANGE
		}

		var songJson:Dynamic = parseJSONshit(rawJson);
		if(jsonInput != 'events') StageData.loadDirectory(songJson);
		onLoadJson(songJson);
		return songJson;
	}

		public static function parseJSONshit(rawJson:String):SwagSong
	{
		var parsed:Dynamic = Json.parse(rawJson);

		// Detecta se é uma chart da Codename Engine
		if (parsed.codenameChart == true || parsed.strumLines != null)
		{
			return convertCodenameChart(parsed);
		}

		return cast parsed.song;
	}

	private static function convertCodenameChart(cData:Dynamic):SwagSong
	{
		var songName:String = (cData.meta != null && cData.meta.name != null) ? cData.meta.name : "Test";
		var bpm:Float = (cData.meta != null && cData.meta.bpm != null) ? cData.meta.bpm : 150.0;
		var needsVoices:Bool = (cData.meta != null && cData.meta.needsVoices != null) ? cData.meta.needsVoices : true;

		var swagSong:SwagSong = {
			song: songName,
			notes: [],
			events: [],
			bpm: bpm,
			needsVoices: needsVoices,
			speed: cData.scrollSpeed != null ? cData.scrollSpeed : 1.0,
			player1: 'bf',
			player2: 'dad',
			gfVersion: 'gf',
			stage: cData.stage != null ? cData.stage : 'stage',
			extraLines: []
		};

		var sLines:Array<Dynamic> = cData.strumLines != null ? cData.strumLines : [];
		var noteTypes:Array<String> = cData.noteTypes != null ? cData.noteTypes : [];
		var stepCrochet:Float = (60 / bpm) * 1000 / 4;

		// 1. Mapeia personagens e cria extraLines para a 3ª strumline em diante
		for (i in 0...sLines.length)
		{
			var line = sLines[i];
			var chars:Array<String> = line.characters != null ? line.characters : ['bf'];
			var mainChar:String = chars.length > 0 ? chars[0] : 'bf';

			if (i == 0)
			{
				swagSong.player2 = mainChar;
			}
			else if (i == 1)
			{
				swagSong.player1 = mainChar;
			}
			else
			{
				swagSong.extraLines.push({
					chars: chars,
					player: (line.type == 1), // 1 = PLAYER na Codename
					tag: line.position != null ? line.position : 'extra_$i',
					hideNotes: (line.visible == false) // Mapeia visible: false da Codename para seu hideNotes!
				});
			}
		}

		// 2. Converte eventos da Codename (Camera Movement, BPM Change, etc.)
		var camEvents:Array<Dynamic> = [];
		if (cData.events != null)
		{
			var eventsList:Array<Dynamic> = cData.events;
			for (ev in eventsList)
			{
				var evName:String = ev.name;
				var evTime:Float = ev.time;
				var params:Array<Dynamic> = ev.params != null ? ev.params : [];

				if (evName == "Camera Movement")
				{
					camEvents.push({time: evTime, target: params[0]});
				}
				else if (evName == "BPM Change")
				{
					camEvents.push({time: evTime, bpm: params[0]});
				}
				else
				{
					// Outros eventos vão para o array de eventos da Psych
					var v1:String = params.length > 0 ? Std.string(params[0]) : "";
					var v2:String = params.length > 1 ? Std.string(params[1]) : "";
					swagSong.events.push([evTime, [[evName, v1, v2]]]);
				}
			}
		}

		// Helper para garantir que a seção exista
		function getOrCreateSection(secIdx:Int):SwagSection
		{
			while (swagSong.notes.length <= secIdx)
			{
				swagSong.notes.push({
					sectionBeats: 4,
					bpm: bpm,
					changeBPM: false,
					mustHitSection: true,
					gfSection: false,
					sectionNotes: [],
					altAnim: false
				});
			}
			return swagSong.notes[secIdx];
		}

		// Aplica mudanças de câmera e BPM nas seções
		for (ce in camEvents)
		{
			var secIdx:Int = Math.floor(ce.time / (stepCrochet * 16));
			if (secIdx < 0) secIdx = 0;
			var sec = getOrCreateSection(secIdx);

			if (ce.target != null)
			{
				sec.mustHitSection = (ce.target == 1);
				sec.gfSection = (ce.target == 2);
			}
			if (ce.bpm != null)
			{
				sec.changeBPM = true;
				sec.bpm = ce.bpm;
			}
		}

		// 3. Converte todas as notas das StrumLines
		for (lineIdx in 0...sLines.length)
		{
			var notes:Array<Dynamic> = sLines[lineIdx].notes;
			if (notes == null) continue;

			for (n in notes)
			{
				var time:Float = n.time;
				var secIdx:Int = Math.floor(time / (stepCrochet * 16));
				if (secIdx < 0) secIdx = 0;
				var sec = getOrCreateSection(secIdx);

				var mappedData:Int = n.id;
				if (lineIdx == 0)
				{
					if (sec.mustHitSection) mappedData += 4;
				}
				else if (lineIdx == 1)
				{
					if (!sec.mustHitSection) mappedData += 4;
				}
				else
				{
					// Vai direto para suas extraLines (8-11, 12-15, etc.)
					mappedData = (lineIdx * 4) + n.id;
				}

				var typeName:String = (n.type != null && n.type > 0 && noteTypes[n.type - 1] != null) ? noteTypes[n.type - 1] : "";
				sec.sectionNotes.push([time, mappedData, n.sLen != null ? n.sLen : 0, typeName]);
			}
		}

		return swagSong;
	}
}
