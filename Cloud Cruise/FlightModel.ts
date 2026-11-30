/** Distance between the top and bottom of the first gate, in game units. */
export const STARTING_GATE_GAP = 124;

const CRUISE_ALTITUDE = 320;
const MIN_ALTITUDE = 96;
const MAX_ALTITUDE = 532;
const STARTING_SPEED = 165;
const MAX_CLIMB_SPEED = 330;
const STEP = 1 / 120;
const FULL_TURN = 2 * math.pi;
const GATE_HALF_WIDTH = 29;
const PLANE_HALF_WIDTH = 18;
const PLANE_HALF_HEIGHT = 9;
const CROSSING_DISTANCE = GATE_HALF_WIDTH + PLANE_HALF_WIDTH;

export interface Difficulty {
	speed: number;
	gap: number;
	amplitude: number;
	omega: number; // Angular speed in radians per second.
	spacing: number;
	stage: string;
}

export interface Gate {
	x: number;
	center: number;
	gap: number;
	scored: boolean;
	base?: number;
	phase?: number;
	omega?: number;
	amplitude?: number;
	vy?: number;
}

export interface MovingGate extends Gate {
	base: number;
	phase: number;
	omega: number;
	amplitude: number;
	vy: number;
}

export interface FlightEvent {
	kind: 'crash' | 'pass';
	x: number;
	y: number;
}

function isMoving(gate: Gate | undefined): gate is MovingGate {
	return gate !== undefined && gate.phase !== undefined;
}

function clamp(value: number, low: number, high: number): number {
	return math.max(low, math.min(high, value));
}

/** Shortest distance around a circle, even when the previous phase has grown past a full turn. */
function phaseDifference(a: number, b: number): number {
	const remainder = (a - b + math.pi) % FULL_TURN;
	const wrapped = remainder < 0 ? remainder + FULL_TURN : remainder;
	return math.abs(wrapped - math.pi);
}

/** Successful passes raise the difficulty until the player reaches the fourth stage. */
export function difficulty(score: number): Difficulty {
	const progress = clamp(score / 30, 0, 1);
	let stage = '初入云层';
	if (score >= 30) stage = '王牌巡航';
	else if (score >= 15) stage = '疾风航道';
	else if (score >= 5) stage = '穿云进阶';
	return {
		speed: STARTING_SPEED + 60 * progress,
		gap: STARTING_GATE_GAP - 32 * progress,
		amplitude: 60 + 24 * progress,
		omega: 0.85 + 0.35 * progress,
		spacing: 320,
		stage,
	};
}

/** The plane holds its target altitude. All movement and scoring happen on a fixed time step. */
export class FlightModel {
	state: 'menu' | 'playing' | 'paused' | 'over' = 'menu';
	gates: Gate[] = [];
	events: FlightEvent[] = [];
	score = 0;
	x: number;
	y = CRUISE_ALTITUDE;
	vy = 0;
	target = CRUISE_ALTITUDE;
	input = 0;
	speed = STARTING_SPEED;
	distance = 0;
	acc = 0; // Seconds remaining until the next simulation step.
	spawningEnabled = true;
	time = 0;
	bank = 0;
	lastCenter = CRUISE_ALTITUDE;
	nextHigh?: boolean;

	constructor(public width = 360, private random: (this: void) => number = () => math.random()) {
		this.x = math.min(185, width * 0.28);
	}

	spawnGate(spawnX?: number): void {
		const level = difficulty(this.score);
		if (this.nextHigh === undefined) this.nextHigh = this.random() >= 0.5;
		const base = (this.nextHigh ? 390 : 242) + (this.random() - 0.5) * 8;
		this.nextHigh = !this.nextHigh;
		this.lastCenter = base;

		let phase = this.random() * math.pi * 2;
		let omega = level.omega * (0.9 + 0.2 * this.random());
		const previous = this.gates[this.gates.length - 1];
		if (isMoving(previous)) {
			if (phaseDifference(phase, previous.phase) < 0.6) phase += 1.2;
			if (math.abs(omega - previous.omega) < 0.035) {
				omega = level.omega * (previous.omega >= level.omega ? 0.9 : 1.1);
			}
			if (spawnX !== undefined) {
				// Predict both openings at the instant the plane leaves one gate and enters the next.
				const exitTime = math.max(0, (previous.x - this.x + CROSSING_DISTANCE) / this.speed);
				const enterTime = math.max(0, (spawnX - this.x - CROSSING_DISTANCE) / this.speed);
				const exitHeight = previous.base + math.sin(previous.phase + previous.omega * exitTime) * previous.amplitude;
				const reachable = (candidate: number): boolean => {
					const entryHeight = base + math.sin(candidate + omega * enterTime) * level.amplitude;
					return math.abs(entryHeight - exitHeight) <= 425 - this.speed;
				};
				for (let attempt = 0; attempt < 24 && !reachable(phase); attempt++) {
					phase = this.random() * math.pi * 2;
				}
				if (!reachable(phase)) {
					phase = math.asin(clamp((exitHeight - base) / level.amplitude, -1, 1)) - omega * enterTime;
				}
			}
		}
		this.gates.push({
			x: spawnX ?? this.width + 60,
			center: base + math.sin(phase) * level.amplitude,
			base, phase, omega,
			amplitude: level.amplitude,
			vy: math.cos(phase) * level.amplitude * omega,
			gap: level.gap,
			scored: false,
		});
	}

	start(): void {
		this.state = 'playing';
		this.score = 0;
		this.y = CRUISE_ALTITUDE;
		this.vy = 0;
		this.target = CRUISE_ALTITUDE;
		this.input = 0;
		this.speed = STARTING_SPEED;
		this.distance = 0;
		this.time = 0;
		this.acc = 0;
		this.spawningEnabled = true;
		this.lastCenter = CRUISE_ALTITUDE;
		this.nextHigh = undefined;
		this.gates = [];
		this.events = [];
		this.spawnGate();
	}

	setTarget(y: number): void {
		this.target = clamp(y, MIN_ALTITUDE, MAX_ALTITUDE);
	}

	release(): void {
		this.input = 0;
		this.setTarget(this.y + this.vy * 0.13);
	}

	axis(value: number): void {
		if (value === 0 && this.input !== 0) this.release();
		else this.input = value;
	}

	pause(): void {
		if (this.state === 'playing') {
			this.release();
			this.state = 'paused';
		} else if (this.state === 'paused') {
			this.state = 'playing';
		}
	}

	resize(width: number): void {
		const oldX = this.x;
		this.width = width;
		this.x = math.min(185, width * 0.28);
		for (const gate of this.gates) gate.x = gate.x + this.x - oldX;
	}

	crash(): void {
		if (this.state === 'playing') {
			this.state = 'over';
			this.events.push({kind: 'crash', x: this.x, y: this.y});
		}
	}

	step(dt: number): void {
		this.time += dt;
		const level = difficulty(this.score);
		this.speed = level.speed;
		if (this.input !== 0) this.setTarget(this.target + this.input * MAX_CLIMB_SPEED * dt);

		// A damped spring steers toward the target altitude; releasing input gradually levels the plane.
		const acceleration = clamp((this.target - this.y) * 65 - this.vy * 14, -1800, 1800);
		this.vy = clamp(this.vy + acceleration * dt, -MAX_CLIMB_SPEED, MAX_CLIMB_SPEED);
		this.y += this.vy * dt;
		if (this.y < MIN_ALTITUDE) {
			this.y = MIN_ALTITUDE;
			this.vy = math.max(0, this.vy);
		} else if (this.y > MAX_ALTITUDE) {
			this.y = MAX_ALTITUDE;
			this.vy = math.min(0, this.vy);
		}
		this.bank = this.vy * 0.08;
		this.distance += this.speed * dt;

		const last = this.gates[this.gates.length - 1];
		if (this.spawningEnabled && (last === undefined || last.x <= this.width + 60)) {
			this.spawnGate(last === undefined ? undefined : last.x + level.spacing);
		}
		for (let i = this.gates.length - 1; i >= 0; i--) {
			const gate = this.gates[i];
			gate.x -= this.speed * dt;
			if (isMoving(gate)) {
				gate.phase += gate.omega * dt;
				gate.center = gate.base + math.sin(gate.phase) * gate.amplitude;
				gate.vy = math.cos(gate.phase) * gate.amplitude * gate.omega;
			}
			if (math.abs(gate.x - this.x) < CROSSING_DISTANCE) {
				const bottom = gate.center - gate.gap / 2;
				const top = gate.center + gate.gap / 2;
				if (this.y - PLANE_HALF_HEIGHT < bottom || this.y + PLANE_HALF_HEIGHT > top) {
					this.crash();
					return;
				}
			}
			if (!gate.scored && gate.x + GATE_HALF_WIDTH < this.x - PLANE_HALF_WIDTH) {
				gate.scored = true;
				this.score++;
				this.events.push({kind: 'pass', x: this.x, y: this.y});
			}
			if (gate.x < -65) this.gates.splice(i, 1);
		}
	}

	update(dt: number): void {
		if (this.state !== 'playing') return;
		this.acc += math.min(dt, 0.1);
		while (this.acc >= STEP && this.state === 'playing') {
			this.acc -= STEP;
			this.step(STEP);
		}
	}
}

/** Retain the Lua entry point used by existing projects: require('FlightModel').new(width, random). */
function createFlightModel(width?: number, random?: (this: void) => number): FlightModel {
	return new FlightModel(width, random);
}
export {createFlightModel as new};
