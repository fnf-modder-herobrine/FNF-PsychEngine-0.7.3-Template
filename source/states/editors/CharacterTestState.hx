package states.editors;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxCamera;
import flixel.sound.FlxSound;
import flixel.addons.ui.FlxUI;
import flixel.addons.ui.FlxUITabMenu;
import flixel.addons.ui.FlxUIInputText;
import flixel.addons.ui.FlxUIButton;
import flixel.addons.ui.FlxUICheckBox;
import flixel.group.FlxGroup.FlxTypedGroup;
import backend.Song;
import backend.Conductor;
import objects.Character;
import objects.StrumNote;

class CharacterTestState extends backend.MusicBeatState
{
    var character:Character;
    var UI_box:FlxUITabMenu;
    var camUI:FlxCamera;
    
    var characterInput:FlxUIInputText;
    var songInput:FlxUIInputText;
    var playAsPlayerCheckbox:FlxUICheckBox;
    
    var strumLines:FlxTypedGroup<StrumNote>;
    var filteredNotes:Array<Dynamic> = [];
    var playAsPlayer:Bool = true;
    var vocals:FlxSound;

    override function create()
    {
        super.create();
        FlxG.mouse.visible = true;

        camUI = new FlxCamera();
        camUI.bgColor.alpha = 0;
        FlxG.cameras.add(camUI, false);

        var bg:FlxSprite = new FlxSprite(-600, -200).loadGraphic(backend.Paths.image('stageback'));
        bg.scrollFactor.set(0.9, 0.9);
        add(bg);

        var stageFront:FlxSprite = new FlxSprite(-650, 600).loadGraphic(backend.Paths.image('stagefront'));
        stageFront.scrollFactor.set(0.9, 0.9);
        add(stageFront);

        reloadCharacter('bf');

        strumLines = new FlxTypedGroup<StrumNote>();
        strumLines.cameras = [camUI];
        add(strumLines);
        for (i in 0...4) {
            var strum:StrumNote = new StrumNote(80 + (i * 110), 50, i, 0);
            strumLines.add(strum);
        }

        setupUI();

        #if mobile
        addTouchPad("NONE", "B");
        touchPad.cameras = [camUI];
        #end
    }

    function setupUI()
    {
        var tabs = [
            {name: "char", label: 'Character'},
            {name: "song", label: 'Song & Chart'}
        ];

        UI_box = new FlxUITabMenu(null, tabs, true);
        UI_box.resize(300, 300);
        UI_box.x = FlxG.width - UI_box.width - 20;
        UI_box.y = 20;
        UI_box.scrollFactor.set();
        UI_box.cameras = [camUI];
        add(UI_box);

        addCharacterUI();
        addSongUI();
    }

    function addCharacterUI()
    {
        var tab_char = new FlxUI(null, UI_box);
        tab_char.name = "char";

        characterInput = new FlxUIInputText(10, 30, 150, 'bf', 8);
        
        var loadCharBtn = new FlxUIButton(170, 28, "Load Char", function() {
            reloadCharacter(characterInput.text.trim());
        });

        playAsPlayerCheckbox = new FlxUICheckBox(10, 80, null, null, "Play as Player", 100);
        playAsPlayerCheckbox.checked = playAsPlayer;
        playAsPlayerCheckbox.callback = function() {
            playAsPlayer = playAsPlayerCheckbox.checked;
            reloadCharacter(characterInput.text.trim());
        };

        tab_char.add(characterInput);
        tab_char.add(loadCharBtn);
        tab_char.add(playAsPlayerCheckbox);
        UI_box.addGroup(tab_char);
    }

    function addSongUI()
    {
        var tab_song = new FlxUI(null, UI_box);
        tab_song.name = "song";

        songInput = new FlxUIInputText(10, 30, 150, 'bopeebo', 8);

        var loadSongBtn = new FlxUIButton(170, 28, "Load & Test", function() {
            startChartTest(songInput.text.trim());
        });

        tab_song.add(songInput);
        tab_song.add(loadSongBtn);
        UI_box.addGroup(tab_song);
    }

    function reloadCharacter(charName:String)
    {
        if(character != null) {
            remove(character);
            character.destroy();
        }
        
        character = new Character(400, 130, charName, playAsPlayer);
        character.x += character.positionArray[0];
        character.y += character.positionArray[1];
        add(character);
    }

    function startChartTest(songName:String)
    {
        filteredNotes = [];
        if (vocals != null) {
            vocals.stop();
            vocals.destroy();
            vocals = null;
        }
        
        try {
            var formatted:String = backend.Paths.formatToSongPath(songName);
            var fullChart = Song.loadFromJson(formatted, formatted);
            Conductor.bpm = fullChart.bpm;

            FlxG.sound.playMusic(backend.Paths.inst(fullChart.song, fullChart.instSuffix), 1, false);

            if (fullChart.needsVoices) {
                var vSound = backend.Paths.voices(fullChart.song, fullChart.vocalsSuffix);
                if (vSound != null) {
                    vocals = new FlxSound().loadEmbedded(vSound);
                    FlxG.sound.list.add(vocals);
                    vocals.play();
                }
            }

            for (section in fullChart.notes) {
                for (noteData in section.sectionNotes) {
                    var raw:Int = Std.int(noteData[1]);
                    if (raw >= 8) continue; // Ignora extraLines aqui
                    var isPlayerNote = (raw > 3);
                    if (section.mustHitSection) isPlayerNote = !isPlayerNote;

                    if ((playAsPlayer && isPlayerNote) || (!playAsPlayer && !isPlayerNote)) {
                        filteredNotes.push(noteData);
                    }
                }
            }
            filteredNotes.sort(function(a, b) return Std.int(a[0] - b[0]));
        } catch(e:Dynamic) {
            trace("Erro ao carregar o chart: " + e);
        }
    }

    override function update(elapsed:Float)
    {
        super.update(elapsed);

        if (FlxG.sound.music != null && FlxG.sound.music.playing)
        {
            Conductor.songPosition = FlxG.sound.music.time;

            while (filteredNotes.length > 0 && filteredNotes[0][0] <= Conductor.songPosition)
            {
                var currentNote = filteredNotes.shift();
                var direction:Int = Std.int(currentNote[1]) % 4;

                var singAnims:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];
                character.playAnim(singAnims[direction], true);
                character.holdTimer = 0;

                strumLines.members[direction].playAnim('confirm', true);
                strumLines.members[direction].resetAnim = 0.15;
            }
        }

        if (character != null && character.getAnimationName().startsWith('sing')) {
            character.holdTimer += elapsed;
            if (character.holdTimer >= Conductor.stepCrochet * 0.0011 * character.singDuration) {
                character.dance();
                character.holdTimer = 0;
            }
        }

        if (FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.BACKSPACE #if mobile || touchPad.buttonB.justPressed #end #if android || FlxG.android.justReleased.BACK #end) {
            if (FlxG.sound.music != null) FlxG.sound.music.stop();
            if (vocals != null) {
                vocals.stop();
                vocals.destroy();
            }
            FlxG.mouse.visible = false;
            backend.MusicBeatState.switchState(new states.editors.MasterEditorMenu());
            FlxG.sound.playMusic(backend.Paths.music('freakyMenu'));
        }
    }
}
