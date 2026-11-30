import { Audio, Color, Content, Director, DrawNode, Label, Node, Path, Size, tolua, TypeName, Vec2, View } from "Dora";
import { FlightModel } from "FlightModel";
import * as Art from "FlightArt";

const FLIGHT_HEIGHT = 640;
const model = new FlightModel(360);
const root = Node();
root.anchor = Vec2(0, 0);
root.addTo(Director.entry);

const scenery = DrawNode();
scenery.addTo(root);
const deck = Node();
deck.addTo(root);
const card = DrawNode();
card.addTo(root);
const cardLabels = Node();
cardLabels.addTo(root);

const bestFile = Path(Content.writablePath, "cloud-cruise-best.txt");
let best = 0;
pcall(() => {
	if (Content.exist(bestFile)) best = tonumber(Content.load(bestFile)) ?? 0;
});

function saveBest(): void {
	if (model.score <= best) return;
	best = model.score;
	pcall(() => Content.save(bestFile, tostring(best)));
}

function label(parent: Node.Type, value: string, size: number, tint = Art.ink): Label.Type {
	const result = Label("sarasa-mono-sc-regular", size, true);
	if (!result) throw new Error("Missing Dora font");
	result.text = value;
	result.color = Color(tint);
	result.addTo(parent);
	return result;
}

const title = label(deck, "云际巡航", 25);
const score = label(deck, "穿越  00", 15);
const record = label(deck, "最佳  00", 13, Art.muted);
const pauseIcon = label(deck, "Ⅱ", 18);
const soundIcon = label(deck, "♪", 22);
const heading = label(cardLabels, "云际巡航", 28);
const subtitle = label(cardLabels, "拖动升降，松手平飞", 14, Art.muted);
const detail = label(cardLabels, "穿越移动航道，挑战渐进难度", 12, Art.muted);
const actionLabel = label(cardLabels, "开 始 飞 行", 16, 0xfffffcf0);
const restartLabel = label(cardLabels, "", 12, Art.muted);

let width = 360;
let lastViewWidth = 0;
let lastViewHeight = 0;

function layout(): void {
	// A fixed logical height keeps the flight controls and plane at the same scale.
	const view = View.size;
	const scale = view.height / FLIGHT_HEIGHT;
	width = math.max(320, view.width / scale);
	const camera = tolua.cast(Director.currentCamera, TypeName.Camera2D);
	if (camera) camera.zoom = scale;
	root.position = Vec2(-width / 2, -FLIGHT_HEIGHT / 2);
	root.size = Size(width, FLIGHT_HEIGHT);
	model.resize(width);

	title.position = Vec2(91, 604);
	score.position = Vec2(88, 570);
	record.position = Vec2(width - 87, 570);
	pauseIcon.position = Vec2(width - 34, 604);
	soundIcon.position = Vec2(width - 76, 604);
	heading.position = Vec2(width / 2, 382);
	subtitle.position = Vec2(width / 2, 343);
	detail.position = Vec2(width / 2, 315);
	actionLabel.position = Vec2(width / 2, 250);
	restartLabel.position = Vec2(width / 2, 205);
	lastViewWidth = view.width;
	lastViewHeight = view.height;
}
layout();

type TrailPoint = { x: number; y: number; born: number };
type Spark = { x: number; y: number; vx: number; vy: number; life: number };
const trail: TrailPoint[] = [];
const sparks: Spark[] = [];
const keys = new Set<string>();
let clock = 0;
let muted = false;
let dragging = false;
let dragStartY = 0;
let dragStartTarget = 320;

function beep(sound: "start" | "pass" | "crash"): void {
	if (!muted) pcall(() => Audio.play("Audio/" + sound + ".wav"));
}

function resetInput(): void {
	dragging = false;
	keys.clear();
}

function startFlight(): void {
	saveBest();
	model.start();
	trail.length = 0;
	sparks.length = 0;
	resetInput();
	beep("start");
}

function activateCard(): void {
	if (model.state === "menu" || model.state === "over") startFlight();
	else if (model.state === "paused") model.pause();
}

root.onTapBegan(touch => {
	if (!touch.first) return;
	const {x, y} = touch.location;
	if (y > 581) {
		if (x > width - 54) {
			model.pause();
			resetInput();
		} else if (x > width - 97) {
			muted = !muted;
		}
		return;
	}
	if (model.state !== "playing") {
		if (x > width / 2 - 110 && x < width / 2 + 110 && y > 225 && y < 275) activateCard();
		else if (model.state === "paused" && y > 185 && y < 221) startFlight();
		return;
	}
	dragging = true;
	dragStartY = y;
	dragStartTarget = model.target;
});
root.onTapMoved(touch => {
	if (touch.first && dragging && model.state === "playing") {
		model.setTarget(dragStartTarget + (touch.location.y - dragStartY) * 1.25);
	}
});
root.onTapEnded(touch => {
	if (touch.first && dragging) {
		dragging = false;
		model.release();
	}
});
root.onKeyDown(key => {
	keys.add(key);
	switch (key) {
		case "Space":
		case "Return":
			if (model.state === "playing") model.pause();
			else activateCard();
			break;
		case "P":
		case "Escape":
			model.pause();
			resetInput();
			break;
		case "R": startFlight(); break;
		case "M": muted = !muted; break;
	}
});
root.onKeyUp(key => { keys.delete(key); });
root.onAppEvent(event => {
	if (event === "DidEnterBackground") {
		resetInput();
		if (model.state === "playing") model.pause();
		saveBest();
	}
});

function updateFlight(dt: number): void {
	if (model.state === "playing") {
		const up = keys.has("Up") || keys.has("W");
		const down = keys.has("Down") || keys.has("S");
		model.axis((up ? 1 : 0) - (down ? 1 : 0));
		model.update(dt);
		if (trail.length === 0 || clock - trail[trail.length - 1].born > 0.025) {
			trail.push({x: model.x - 27, y: model.y, born: clock});
		}
	}
	for (const event of model.events) {
		if (event.kind === "pass") beep("pass");
		else if (event.kind === "crash") {
			beep("crash");
			saveBest();
			resetInput();
			for (let i = 1; i <= 22; i++) {
				const angle = i * 2.39996;
				const speed = 30 + i * 4;
				sparks.push({x: model.x, y: model.y, vx: math.cos(angle) * speed, vy: math.sin(angle) * speed, life: 1});
			}
		}
	}
	model.events.length = 0;
}

function drawFlight(dt: number): void {
	scenery.clear();
	Art.sky(scenery, width, clock, model.state === "menu" ? clock * 20 : model.distance);
	for (const gate of model.gates) Art.gate(scenery, gate, clock);

	for (let i = trail.length - 1; i >= 0; i--) {
		const point = trail[i];
		if (model.state === "playing") point.x -= model.speed * dt;
		const age = clock - point.born;
		if (age > 1 || point.x < -20) trail.splice(i, 1);
		else Art.dot(scenery, point.x, point.y, 1.1 + age * 2.5, 0x50ffffff);
	}
	const planeY = model.state === "menu" ? 320 + math.sin(clock * 1.5) * 6 : model.y;
	const bank = model.state === "menu" ? math.sin(clock) * 3 : model.bank;
	Art.plane(scenery, model.x, planeY, bank, clock, 1);

	for (let i = sparks.length - 1; i >= 0; i--) {
		const spark = sparks[i];
		spark.life -= dt;
		spark.x += spark.vx * dt;
		spark.y += spark.vy * dt;
		spark.vy -= 90 * dt;
		if (spark.life <= 0) sparks.splice(i, 1);
		else Art.dot(scenery, spark.x, spark.y, spark.life * 3.5, i % 2 === 1 ? Art.orange : 0xffffe1a3);
	}
}

function drawDeck(): void {
	Art.box(scenery, 0, 554, width, 86, 0xeaf3f5e9);
	Art.line(scenery, 20, 552, width - 20, 552, 0.7, 0xff80a2a7);
	Art.pill(scenery, width - 95, 585, 38, 37, 0xffe3eae0);
	Art.pill(scenery, width - 53, 585, 38, 37, 0xffe3eae0);
	score.text = string.format("穿越  %02d", model.score);
	record.text = string.format("最佳  %02d", math.max(best, model.score));
	soundIcon.text = muted ? "×" : "♪";
	pauseIcon.text = model.state === "paused" ? "▶" : "Ⅱ";
}

function drawCard(): void {
	card.clear();
	cardLabels.visible = model.state !== "playing";
	if (!cardLabels.visible) return;
	const center = width / 2;
	Art.box(card, 0, 0, width, 553, 0x66416471);
	Art.box(card, center - 143, 181, 286, 269, 0x20324950);
	Art.box(card, center - 141, 187, 282, 269, 0xfffff7e7);
	Art.box(card, center - 141, 450, 72, 6, Art.orange);
	Art.pill(card, center - 110, 226, 220, 48, Art.orange);

	if (model.state === "menu") {
		heading.text = "云际巡航";
		subtitle.text = "拖动升降，松手平飞";
		detail.text = "穿越移动航道，挑战渐进难度";
		actionLabel.text = "开 始 飞 行";
		restartLabel.text = "";
	} else if (model.state === "paused") {
		heading.text = "飞行暂停";
		subtitle.text = `已穿越 ${model.score} 道障碍`;
		detail.text = "飞机将保持当前飞行状态";
		actionLabel.text = "继 续 飞 行";
		restartLabel.text = "重新开始";
	} else {
		heading.text = "本次飞行结束";
		subtitle.text = `穿越 ${model.score} 道障碍  ·  最佳 ${best}`;
		detail.text = "提前调整高度，对准航道";
		actionLabel.text = "再 飞 一 次";
		restartLabel.text = "";
	}
}

const debugEnabled = Content.exist("test-mode.txt");
const debugFile = Path(Content.writablePath, "flight-debug.json");
let lastDebugTime = 0;
function updateDebugFile(): void {
	if (!debugEnabled || clock - lastDebugTime <= 0.08) return;
	lastDebugTime = clock;
	let nearest: (typeof model.gates)[number] | undefined;
	for (const gate of model.gates) {
		if (gate.x > model.x - 48 && (!nearest || gate.x < nearest.x)) nearest = gate;
	}
	const snapshot = string.format(
		'{"state":"%s","y":%.3f,"vy":%.3f,"target":%.3f,"score":%d,"best":%d,"width":%.2f,"x":%.2f,"gateX":%.2f,"gateY":%.2f,"gap":%.2f,"speed":%.2f,"muted":%s}',
		model.state, model.y, model.vy, model.target, model.score, best, width, model.x,
		nearest?.x ?? -999, nearest?.center ?? 320, nearest?.gap ?? 192, model.speed, tostring(muted)
	);
	Content.save(debugFile, snapshot);
}

root.schedule(dt => {
	dt = math.min(dt, 0.05);
	clock += dt;
	const view = View.size;
	if (view.width !== lastViewWidth || view.height !== lastViewHeight) layout();
	updateFlight(dt);
	drawFlight(dt);
	drawDeck();
	drawCard();
	updateDebugFile();
	return false;
});

export default root;
