package objects;

import flixel.graphics.FlxGraphic;
import flixel.math.FlxPoint;

class HealthIcon extends FlxSprite
{
	public var sprTracker:FlxSprite;
	private var isOldIcon:Bool = false;
	private var isPlayer:Bool = false;
	private var char:String = '';

	// --- RECURSOS DA CODENAME ENGINE ---
	public var animated:Bool = false;
	public var healthSteps:Map<Int, Dynamic> = new Map<Int, Dynamic>();
	public var curAnimState:Dynamic = -1;
	public var extraOffsets:FlxPoint = new FlxPoint(0, 0);
	public var defaultScale:Float = 1.0;

	public function new(char:String = 'bf', isPlayer:Bool = false, ?allowGPU:Bool = true)
	{
		super();
		isOldIcon = (char == 'bf-old');
		this.isPlayer = isPlayer;
		changeIcon(char, allowGPU);
		scrollFactor.set();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (sprTracker != null)
			setPosition(sprTracker.x + sprTracker.width + 12, sprTracker.y - 30);
	}

	private var iconOffsets:Array<Float> = [];
	public function changeIcon(char:String, ?allowGPU:Bool = true) {
		if(this.char != char) {
			this.char = char;
			animated = false;
			extraOffsets.set(0, 0);
			healthSteps.clear();
			curAnimState = -1;

			var name:String = 'icons/' + char;
			var codenameFolderIcon:String = 'icons/' + char + '/icon';
			var codenameXmlPath:String = 'images/icons/' + char + '/data.xml';

			var hasAnimatedFiles:Bool = Paths.fileExists('images/' + codenameFolderIcon + '.png', IMAGE)
				&& Paths.fileExists('images/' + codenameFolderIcon + '.xml', TEXT)
				&& Paths.fileExists(codenameXmlPath, TEXT);

			var xmlData:Xml = null;
			if (hasAnimatedFiles) {
				try {
					xmlData = Xml.parse(Paths.getTextFromFile(codenameXmlPath)).firstElement();
					if (xmlData != null) animated = true;
				} catch (e:Dynamic) {
					trace('Erro ao ler data.xml do icone $char: $e');
					animated = false;
				}
			}

			if (animated && xmlData != null) {
				frames = Paths.getSparrowAtlas(codenameFolderIcon);
				var iconIsPlayer:Bool = (xmlData.exists("facing") && xmlData.get("facing").toLowerCase() == "left");

				if (xmlData.exists("offsetX")) extraOffsets.x = Std.parseFloat(xmlData.get("offsetX"));
				if (xmlData.exists("offsetY")) extraOffsets.y = Std.parseFloat(xmlData.get("offsetY"));

				var parsedSteps:Map<Int, Dynamic> = new Map<Int, Dynamic>();

				for (node in xmlData.elements()) {
					switch (node.nodeName) {
						case "anim":
							var animName:String = node.get("name");
							var prefix:String = node.get("anim");
							var fps:Int = node.exists("fps") ? Std.parseInt(node.get("fps")) : 24;
							var looped:Bool = (node.exists("looped") && node.get("looped").toLowerCase() == "true")
								|| (node.exists("loop") && node.get("loop").toLowerCase() == "true");

							if (animName != null && prefix != null) {
								animation.addByPrefix(animName, prefix, fps, looped, isPlayer != iconIsPlayer);
							}

						case "transition":
							var from:String = node.get("from");
							var to:String = node.get("to");
							var prefix:String = node.get("anim");
							var fps:Int = node.exists("fps") ? Std.parseInt(node.get("fps")) : 24;

							if (from != null && to != null && prefix != null) {
								var transName:String = 'from-$from-to-$to';
								animation.addByPrefix(transName, prefix, fps, false, isPlayer != iconIsPlayer);
							}

						case "step":
							if (node.exists("percent") && node.exists("name")) {
								parsedSteps.set(Std.parseInt(node.get("percent")), node.get("name"));
							}
					}
				}

				if (Lambda.count(parsedSteps) > 0) {
					healthSteps = parsedSteps;
				} else {
					if (animation.exists("losing")) {
						healthSteps.set(0, "losing");
						healthSteps.set(20, "neutral");
					} else {
						healthSteps.set(0, "neutral");
					}
					if (animation.exists("winning")) {
						healthSteps.set(80, "winning");
					}
				}

				animation.finishCallback = function(animName:String) {
					if (animName.startsWith("from-")) {
						var nextAnim:String = animName.substr(animName.lastIndexOf('-') + 1);
						if (animation.exists(nextAnim)) animation.play(nextAnim, true);
					}
				};

				setGraphicSize(150);
				updateHitbox();
				defaultScale = xmlData.exists("scale") ? Std.parseFloat(xmlData.get("scale")) : scale.x;
				scale.set(defaultScale, defaultScale);
				updateHitbox();

				updateIconAnim(50);
			} else {
				// Modo Estático (Psych + suporte a 3+ frames da Codename)
				if(!Paths.fileExists('images/' + name + '.png', IMAGE)) {
					if (Paths.fileExists('images/' + codenameFolderIcon + '.png', IMAGE))
						name = codenameFolderIcon;
					else
						name = 'icons/icon-' + char;
				}
				if(!Paths.fileExists('images/' + name + '.png', IMAGE)) name = 'icons/icon-face';

				var graphic = Paths.image(name, allowGPU);
				var iconAmt:Int = Math.max(1, Math.round(graphic.width / graphic.height));
				var iconWidth:Int = Math.floor(graphic.width / iconAmt);

				loadGraphic(graphic, true, iconWidth, Math.floor(graphic.height));
				iconOffsets[0] = (width - 150) / 2;
				iconOffsets[1] = (height - 150) / 2;
				updateHitbox();

				animation.add(char, [for (i in 0...iconAmt) i], 0, false, isPlayer);
				animation.play(char);

				if (iconAmt >= 2) {
					healthSteps.set(0, 1);  // losing
					healthSteps.set(20, 0); // neutral
				} else {
					healthSteps.set(0, 0);
				}
				if (iconAmt >= 3) {
					healthSteps.set(80, 2); // winning!
				}
			}

			if(char.endsWith('-pixel'))
				antialiasing = false;
			else
				antialiasing = ClientPrefs.data.antialiasing;
		}
	}

	/**
	 * Chame esta função no PlayState.update passando a vida de 0 a 100 (ex: healthBar.percent)
	 */
	public function updateIconAnim(healthPercent:Float):Void
	{
		var targetAnim:Dynamic = null;
		var oldKey:Int = -1;

		for (k => val in healthSteps) {
			if (k > oldKey && k <= healthPercent) {
				oldKey = k;
				targetAnim = val;
			}
		}

		if (targetAnim != null && curAnimState != targetAnim) {
			if (animated) {
				var transAnim:String = 'from-$curAnimState-to-$targetAnim';
				if (animation.exists(transAnim)) {
					animation.play(transAnim, true);
				} else if (animation.exists(Std.string(targetAnim))) {
					animation.play(Std.string(targetAnim), true);
				}
			} else if (animation.curAnim != null) {
				animation.curAnim.curFrame = Std.int(targetAnim);
			}
			curAnimState = targetAnim;
		}
	}

	override function updateHitbox()
	{
		super.updateHitbox();
		if (animated) {
			offset.set(extraOffsets.x, extraOffsets.y);
		} else {
			offset.x = iconOffsets[0];
			offset.y = iconOffsets[1];
		}
	}

	public function getCharacter():String {
		return char;
	}
}
