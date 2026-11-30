import {difficulty, FlightModel, Gate, MovingGate} from 'FlightModel';

const STEP = 1 / 120;
let checks = 0;

function check(condition: boolean, message: string): void {
	assert(condition, message);
	checks++;
}

function startFlight(): FlightModel {
	const model = new FlightModel(360, () => 0.5);
	model.start();
	return model;
}

function emptyLane(): FlightModel {
	const model = startFlight();
	model.gates = [];
	model.spawningEnabled = false;
	return model;
}

function advance(model: FlightModel, seconds: number): void {
	for (let i = 0; i < math.floor(seconds * 120); i++) model.update(STEP);
}

function seededRandom(seed: number): (this: void) => number {
	return () => {
		seed = (seed * 48271) % 2147483647;
		return seed / 2147483647;
	};
}

function moving(gate: Gate): MovingGate {
	assert(gate.phase !== undefined, 'expected a moving gate');
	return gate as MovingGate;
}

function testFlightControls(): void {
	const idle = emptyLane();
	advance(idle, 4);
	check(math.abs(idle.y - 320) < 0.01, 'no gravity without input');
	check(math.abs(idle.vy) < 0.01, 'idle stable');

	const drag = emptyLane();
	drag.setTarget(430);
	advance(drag, 1);
	check(drag.y > 410, 'climb');
	drag.release();
	advance(drag, 2);
	const restingHeight = drag.y;
	advance(drag, 1);
	check(math.abs(drag.y - restingHeight) < 0.15, 'release stabilizes');
	check(math.abs(drag.vy) < 0.2, 'no perpetual drift');
	drag.setTarget(210);
	advance(drag, 1.5);
	check(drag.y < 230, 'descent');
	drag.setTarget(-999);
	advance(drag, 3);
	check(drag.y >= 96, 'lower flight limit');
	drag.setTarget(999);
	advance(drag, 3);
	check(drag.y <= 532, 'upper flight limit');

	const keyboard = startFlight();
	keyboard.axis(1);
	advance(keyboard, 0.6);
	check(keyboard.y > 360, 'keyboard climb');
	keyboard.axis(0);
	advance(keyboard, 2);
	const releasedHeight = keyboard.y;
	advance(keyboard, 0.3);
	check(math.abs(keyboard.y - releasedHeight) < 0.2, 'keyboard release');

	const paused = startFlight();
	paused.pause();
	const height = paused.y;
	const gateX = paused.gates[0].x;
	advance(paused, 1);
	check(paused.y === height && paused.gates[0].x === gateX, 'pause freezes');
	paused.pause();
	check(paused.state === 'playing', 'resume');
}

function testPassesAndCollisions(): void {
	const collision = startFlight();
	collision.gates = [{x: collision.x, center: collision.y + 160, gap: 160, scored: false}];
	collision.update(1 / 60);
	check(collision.state === 'over', 'hit obstacle');

	const safe = startFlight();
	safe.gates = [{x: safe.x, center: safe.y, gap: 160, scored: false}];
	safe.update(1 / 60);
	check(safe.state === 'playing', 'safe gap');

	const pass = startFlight();
	pass.gates = [{x: pass.x - 50, center: pass.y, gap: 160, scored: false}];
	pass.update(1 / 60);
	check(pass.score === 1, 'score once');
	advance(pass, 0.2);
	check(pass.score === 1, 'no repeat score');
}

function testSimulationLimits(): void {
	const fast = emptyLane();
	const slow = emptyLane();
	fast.setTarget(400);
	slow.setTarget(400);
	advance(fast, 1);
	for (let i = 0; i < 60; i++) slow.update(1 / 60);
	check(math.abs(fast.y - slow.y) < 0.01, 'frame rate independent');

	const highScore = startFlight();
	highScore.score = 9999;
	advance(highScore, 0.1);
	check(highScore.speed <= 225, 'speed capped');
	highScore.spawnGate();
	check(highScore.gates[highScore.gates.length - 1].gap >= 92, 'gap remains playable');

	const resized = startFlight();
	const distance = resized.gates[0].x - resized.x;
	resized.resize(900);
	check(math.abs(resized.gates[0].x - resized.x - distance) < 0.1, 'resize keeps time to next gate');
	check(resized.width === 900, 'desktop width');

	const climb = emptyLane();
	climb.setTarget(500);
	for (let tick = 0; tick < 240; tick++) {
		const speed = climb.vy;
		climb.update(STEP);
		check(math.abs(climb.vy) <= 330.01, 'vertical speed capped');
		check(math.abs(climb.vy - speed) <= 1800 / 120 + 0.001, 'acceleration capped');
	}

	const flight = startFlight();
	const gate = flight.gates[0];
	const initialHeight = gate.center;
	advance(flight, 0.5);
	check(math.abs(gate.center - initialHeight) > 1, 'opening moves vertically from first gate');
	flight.pause();
	const pausedHeight = gate.center;
	advance(flight, 1);
	check(gate.center === pausedHeight, 'pause freezes moving opening');
}

function testDifficultyCurve(): void {
	let previous = difficulty(0);
	for (let score = 1; score <= 80; score++) {
		const level = difficulty(score);
		check(level.speed >= previous.speed && level.speed <= 225, 'progressive capped forward speed');
		check(level.amplitude >= previous.amplitude && level.amplitude <= 84, 'progressive capped movement');
		check(level.gap <= previous.gap && level.gap >= 92, 'progressive safe opening');
		check(level.amplitude * level.omega <= 100.81, 'obstacles slower than plane');
		check(level.omega >= previous.omega && level.omega <= 1.2, 'progressive capped oscillation frequency');
		check(level.spacing === 320, 'dense gate spacing stays capped at every stage');
		previous = level;
	}
}

/** A pilot can anticipate an off-screen gate's altitude band, but only tracks motion once it is visible. */
function testReachableRoutes(): void {
	for (let seed = 1; seed <= 128; seed++) {
		const model = new FlightModel(seed % 2 === 0 ? 360 : 910, seededRandom(seed));
		model.start();
		if (seed > 96) {
			model.score = 30;
			model.gates = [];
			model.spawnGate();
		}
		let elapsed = 0;
		while (model.state === 'playing' && model.score < 60 && elapsed < 180) {
			let nearest: Gate | undefined;
			for (const gate of model.gates) {
				if (gate.x > model.x - 48 && (nearest === undefined || gate.x < nearest.x)) nearest = gate;
				assert(gate.center - gate.gap / 2 >= 99.9 && gate.center + gate.gap / 2 <= 532.1, 'opening within flight lane');
			}
			if (nearest !== undefined && math.floor(elapsed * 120) % 12 === 0) {
				const gate = moving(nearest);
				const bandHeight = gate.base > 320 ? 390 : 242;
				const hiddenTarget = model.score === 0 ? 320 : bandHeight;
				model.setTarget(gate.x > model.width + 29 ? hiddenTarget : gate.center + gate.vy * 0.22);
			}
			model.update(STEP);
			elapsed += STEP;
		}
		let context = '';
		for (const gate of model.gates) {
			if (math.abs(gate.x - model.x) < 50) {
				context = string.format(' y=%.1f target=%.1f vy=%.1f gate=%.1f gap=%.1f', model.y, model.target, model.vy, gate.center, gate.gap);
			}
		}
		check(model.score >= 60, `all stages reachable, seed ${seed}, score ${model.score}${context}`);
	}
}

function testGateMotion(): void {
	const sweep = emptyLane();
	sweep.score = 30;
	sweep.spawnGate(10000);
	let minHeight = 999;
	let maxHeight = -999;
	for (let tick = 0; tick < 840; tick++) {
		sweep.update(STEP);
		minHeight = math.min(minHeight, sweep.gates[0].center);
		maxHeight = math.max(maxHeight, sweep.gates[0].center);
	}
	check(maxHeight - minHeight > 167, 'full wide obstacle sweep is observable');

	// Check gate generation alone so the steering controller cannot mask a failure.
	const generation = new FlightModel(360);
	generation.start();
	generation.score = 30;
	for (let i = 0; i < 300; i++) {
		const previous = moving(generation.gates[generation.gates.length - 1]);
		generation.spawnGate();
		const gate = moving(generation.gates[generation.gates.length - 1]);
		const separation = math.abs(previous.base - gate.base);
		check(separation >= 140 && separation <= 156, 'adjacent altitude bands are separated');
		check(math.abs(previous.omega - gate.omega) >= 0.035, 'adjacent gates have different oscillation frequencies');
	}
	for (let seed = 1; seed <= 32; seed++) {
		const idle = new FlightModel(360, seededRandom(seed));
		idle.start();
		advance(idle, 30);
		check(idle.state === 'over', 'independent motion has no permanently safe idle lane');
	}

	const pair = emptyLane();
	pair.score = 30;
	pair.spawnGate(10000);
	pair.spawnGate(10320);
	const first = moving(pair.gates[0]);
	const second = moving(pair.gates[1]);
	let opposing = 0;
	for (let tick = 0; tick < 960; tick++) {
		pair.update(STEP);
		if (first.vy * second.vy < 0) opposing++;
	}
	check(opposing > 120, 'neighboring gates visibly move in opposing directions');
	pair.pause();
	const firstHeight = first.center;
	const secondHeight = second.center;
	advance(pair, 1);
	check(first.center === firstHeight && second.center === secondHeight, 'pause freezes each independent motion');
}

testFlightControls();
testPassesAndCollisions();
testSimulationLimits();
testDifficultyCurve();
testReachableRoutes();
testGateMotion();
print(`FLIGHT_TESTS_PASS ${checks}`);
export default checks;
