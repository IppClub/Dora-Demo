import {Color, DrawNode, Vec2} from "Dora";

export const ink = 0xff203f52;
export const muted = 0xff718f9d;
export const orange = 0xffe76f48;

type Point = [number, number];

export function poly(node: DrawNode.Type, points: Point[], color: number): void {
	const vertices: Vec2.Type[] = [];
	for (const [x, y] of points) vertices.push(Vec2(x, y));
	node.drawPolygon(vertices, Color(color));
}

export function box(node: DrawNode.Type, x: number, y: number, width: number, height: number, color: number): void {
	node.drawPolygon([
		Vec2(x, y), Vec2(x + width, y),
		Vec2(x + width, y + height), Vec2(x, y + height),
	], Color(color));
}

export function dot(node: DrawNode.Type, x: number, y: number, radius: number, color: number): void {
	node.drawDot(Vec2(x, y), radius, Color(color));
}

export function line(node: DrawNode.Type, x1: number, y1: number, x2: number, y2: number, radius: number, color: number): void {
	node.drawSegment(Vec2(x1, y1), Vec2(x2, y2), radius, Color(color));
}

export function pill(node: DrawNode.Type, x: number, y: number, width: number, height: number, color: number): void {
	const radius = height / 2;
	const vertices: Vec2.Type[] = [];
	for (let step = 0; step <= 12; step++) {
		const angle = Math.PI / 2 + step * Math.PI / 12;
		vertices.push(Vec2(x + radius + Math.cos(angle) * radius, y + radius + Math.sin(angle) * radius));
	}
	for (let step = 0; step <= 12; step++) {
		const angle = -Math.PI / 2 + step * Math.PI / 12;
		vertices.push(Vec2(x + width - radius + Math.cos(angle) * radius, y + radius + Math.sin(angle) * radius));
	}
	node.drawPolygon(vertices, Color(color));
}

export function cloud(node: DrawNode.Type, x: number, y: number, scale: number, color = 0x66ffffff): void {
	dot(node, x, y, 17 * scale, color);
	dot(node, x + 19 * scale, y + 8 * scale, 23 * scale, color);
	dot(node, x + 45 * scale, y, 17 * scale, color);
	box(node, x, y - 16 * scale, 45 * scale, 23 * scale, color);
}

// A cloud that scrolls past the left edge reappears beyond the right edge.
function wrap(position: number, period: number): number {
	return position - Math.floor(position / period) * period;
}

export function sky(node: DrawNode.Type, width: number, _time: number, distance: number): void {
	const horizon = Color(0xffffe6c3);
	const zenith = Color(0xff91c6d6);
	node.drawVertices([
		[Vec2(0, 0), horizon], [Vec2(width, 0), horizon], [Vec2(width, 640), zenith],
		[Vec2(0, 0), horizon], [Vec2(width, 640), zenith], [Vec2(0, 640), zenith],
	]);

	const sunX = width * 0.78;
	dot(node, sunX, 461, 49, 0x18ffffff);
	dot(node, sunX, 461, 34, 0x42fff7da);
	dot(node, sunX, 461, 23, 0xfffff5d7);

	for (let index = 0; index < 8; index++) {
		const x = wrap(index * 173 - distance * 0.14, width + 220) - 110;
		const y = 330 + (index * 61) % 185;
		cloud(node, x, y, 0.65 + (index % 3) * 0.22, 0xffd4e7e5);
	}

	const distantRidge: Point[] = [[0, 0]];
	for (let x = -40; x <= width + 45; x += 40) {
		const y = 116 + Math.sin((x + distance * 0.08) * 0.013) * 22 + Math.sin(x * 0.033) * 14;
		distantRidge.push([x, y]);
	}
	distantRidge.push([width, 0]);
	poly(node, distantRidge, 0xffa8c3c1);

	const nearRidge: Point[] = [[0, 0]];
	for (let x = -35; x <= width + 45; x += 35) {
		nearRidge.push([x, 67 + Math.sin((x + distance * 0.16) * 0.021) * 15]);
	}
	nearRidge.push([width, 0]);
	poly(node, nearRidge, 0xff779f9f);

	for (let index = 0; index < 5; index++) {
		const x = wrap(index * 210 - distance * 0.3, width + 240) - 120;
		cloud(node, x, 37 + (index % 2) * 21, 1.9, 0xffd2e1d7);
	}
}

interface GateShape {
	x: number;
	center: number;
	gap: number;
	vy?: number;
}

export function gate(node: DrawNode.Type, opening: GateShape, time: number): void {
	const x = opening.x;
	const lowerEdge = opening.center - opening.gap / 2;
	const upperEdge = opening.center + opening.gap / 2;
	const upperHeight = 554 - upperEdge;

	box(node, x - 25, 0, 50, lowerEdge, 0xff507b86);
	box(node, x - 25, upperEdge, 50, upperHeight, 0xff507b86);
	box(node, x - 18, 0, 8, lowerEdge, 0xff69939c);
	box(node, x - 18, upperEdge, 8, upperHeight, 0xff69939c);
	box(node, x + 17, 0, 8, lowerEdge, 0xff3f6671);
	box(node, x + 17, upperEdge, 8, upperHeight, 0xff3f6671);

	// Striped warning plates mark the two edges that the plane must clear.
	for (const edge of [lowerEdge - 9, upperEdge]) {
		box(node, x - 29, edge, 58, 9, 0xfff2dcc0);
		for (let stripe = -2; stripe <= 2; stripe++) {
			const stripeX = x + stripe * 12;
			poly(node, [
				[stripeX - 5, edge], [stripeX + 1, edge],
				[stripeX + 7, edge + 9], [stripeX + 1, edge + 9],
			], 0xffde8259);
		}
	}
	box(node, x - 29, lowerEdge - 13, 58, 4, 0xff345b66);
	box(node, x - 29, upperEdge + 9, 58, 4, 0xff345b66);
	for (let y = 20; y <= 540; y += 30) {
		if (y < lowerEdge - 20 || y > upperEdge + 20) line(node, x - 9, y, x + 10, y, 1, 0xff416977);
	}

	for (let y = lowerEdge + 18; y <= upperEdge - 18; y += 18) {
		line(node, x, y, x, y + 5, 0.8, 0x44ffffff);
	}
	const direction = (opening.vy ?? 1) >= 0 ? 1 : -1;
	for (const offset of [-7, 7]) {
		const y = opening.center + offset;
		line(node, x - 5, y - direction * 3, x, y + direction * 2, 1.1, 0xaafff4d8);
		line(node, x, y + direction * 2, x + 5, y - direction * 3, 1.1, 0xaafff4d8);
	}
	const pulse = 0.5 + 0.5 * Math.sin(time * 3);
	for (const y of [lowerEdge + 4, upperEdge - 4]) {
		dot(node, x, y, 4 + pulse * 2, 0x33ffe4a8);
		dot(node, x, y, 2.4, 0xffffcc7a);
	}
}

export function plane(node: DrawNode.Type, x: number, y: number, angle: number, time: number, scale = 1): void {
	const radians = angle * Math.PI / 180;
	const cosine = Math.cos(radians);
	const sine = Math.sin(radians);

	function toWorld(localX: number, localY: number): Vec2.Type {
		return Vec2(x + (localX * cosine - localY * sine) * scale, y + (localX * sine + localY * cosine) * scale);
	}
	function shape(points: Point[], color: number): void {
		const vertices: Vec2.Type[] = [];
		for (const [localX, localY] of points) vertices.push(toWorld(localX, localY));
		node.drawPolygon(vertices, Color(color));
	}

	// The back wing and tail sit behind the fuselage. The cockpit and front wing sit above it.
	shape([[-11, 3], [-21, 21], [-11, 21], [8, 4]], 0xffcf6346);
	shape([[-13, 4], [-32, 13], [-33, 5], [-26, -2]], 0xffe66d47);
	shape([[-31, 2], [-16, 8], [13, 7], [26, 1], [21, -5], [-18, -6]], 0xff365c6b);
	shape([[-32, 4], [-14, 11], [12, 10], [26, 4], [21, -2], [-18, -3]], 0xfffff6df);
	shape([[-10, 1], [-21, -21], [-9, -21], [12, 1]], 0xffee8051);
	shape([[-18, -17], [-11, -17], [-10, -20], [-20, -20]], 0xfffff6df);
	shape([[-1, 10], [4, 16], [13, 14], [16, 9]], 0xff365e70);
	shape([[4, 13], [7, 15], [12, 13], [13, 11]], 0xff9ed9e2);
	shape([[-25, 6], [-31, 15], [-25, 15], [-18, 8]], 0xffe77b53);
	node.drawDot(toWorld(22, 4), 3.2 * scale, Color(0xffed8051));

	const bladeHeight = 10 + Math.sin(time * 65) * 6;
	node.drawSegment(toWorld(27, -bladeHeight), toWorld(27, bladeHeight), 1.6 * scale, Color(0xff436779));
	node.drawDot(toWorld(27, 3), 2 * scale, Color(0xffffe3b8));
}
