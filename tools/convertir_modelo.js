// Convierte un modelo .glb generado por IA en uno que Godot puede abrir y que tu GPU aguanta.
//   - Descomprime la geometría Draco (Godot no la lee).
//   - Reduce triángulos con meshoptimizer (por defecto a 60 000).
//   - Deja las texturas como están (webp).
// Uso: node tools/convertir_modelo.js entrada.glb salida.glb [triangulos]
"use strict";
const fs = require("fs");
const path = require("path");
const draco3d = require("./node_modules/draco3d");
const { MeshoptSimplifier, MeshoptDecoder } = require("./node_modules/meshoptimizer");

const [, , inPath, outPath, trisArg] = process.argv;
if (!inPath || !outPath) {
	console.log("Uso: node tools/convertir_modelo.js entrada.glb salida.glb [triangulos]");
	process.exit(1);
}
const TARGET_TRIS = parseInt(trisArg || "60000", 10);

function readGlb(file) {
	const b = fs.readFileSync(file);
	if (b.toString("ascii", 0, 4) !== "glTF") throw new Error("No es un .glb");
	let off = 12, json = null, bin = null;
	while (off < b.length) {
		const len = b.readUInt32LE(off), type = b.toString("ascii", off + 4, off + 8);
		const chunk = b.subarray(off + 8, off + 8 + len);
		if (type === "JSON") json = JSON.parse(chunk.toString("utf8"));
		else if (type.startsWith("BIN")) bin = chunk;
		off += 8 + len;
	}
	return { json, bin };
}

function viewBytes(json, bin, i) {
	const bv = json.bufferViews[i];
	const mo = bv.extensions && bv.extensions.EXT_meshopt_compression;
	if (mo) {
		// Vista comprimida con meshopt: se descomprime aquí.
		const src = bin.subarray(mo.byteOffset || 0, (mo.byteOffset || 0) + mo.byteLength);
		const out = new Uint8Array(mo.count * mo.byteStride);
		MeshoptDecoder.decodeGltfBuffer(out, mo.count, mo.byteStride, src, mo.mode, mo.filter || "NONE");
		return Buffer.from(out.buffer);
	}
	return bin.subarray(bv.byteOffset || 0, (bv.byteOffset || 0) + bv.byteLength);
}

const COMPS = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4 };
const CTYPE = {
	5120: [1, "getInt8", 127], 5121: [1, "getUint8", 255], 5122: [2, "getInt16", 32767],
	5123: [2, "getUint16", 65535], 5125: [4, "getUint32", 1], 5126: [4, "getFloat32", 1],
};

// Lee un accessor normal (sin Draco) como números.
function readAccessor(json, bin, i, asFloat) {
	const acc = json.accessors[i];
	const comps = COMPS[acc.type];
	const [csize, getter, norm] = CTYPE[acc.componentType];
	const out = asFloat ? new Float32Array(acc.count * comps) : new Uint32Array(acc.count * comps);
	if (acc.bufferView === undefined) return { comps, data: out };
	const bv = json.bufferViews[acc.bufferView];
	const bytes = viewBytes(json, bin, acc.bufferView);
	const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
	const stride = bv.byteStride || comps * csize;
	const scale = asFloat && acc.normalized ? 1 / norm : 1;
	for (let e = 0; e < acc.count; e++) {
		const base = (acc.byteOffset || 0) + e * stride;
		for (let c = 0; c < comps; c++) {
			const v = dv[getter](base + c * csize, true);
			out[e * comps + c] = asFloat && acc.normalized && csize < 4 ? Math.max(v * scale, -1) : v;
		}
	}
	return { comps, data: out };
}

function readPlain(json, bin, p) {
	const attrs = {};
	let nPoints = 0;
	for (const [name, idx] of Object.entries(p.attributes)) {
		attrs[name] = readAccessor(json, bin, idx, true);
		if (name === "POSITION") nPoints = json.accessors[idx].count;
	}
	const indices = p.indices !== undefined
		? readAccessor(json, bin, p.indices, false).data
		: Uint32Array.from({ length: nPoints }, (_, k) => k);
	return { indices, attrs, nPoints };
}

function decodeDraco(dm, bytes, attrIds) {
	const decoder = new dm.Decoder();
	const buf = new dm.DecoderBuffer();
	buf.Init(new Int8Array(bytes.buffer, bytes.byteOffset, bytes.byteLength), bytes.byteLength);
	const mesh = new dm.Mesh();
	const st = decoder.DecodeBufferToMesh(buf, mesh);
	if (!st.ok() || mesh.ptr === 0) throw new Error("Draco: " + st.error_msg());
	const nFaces = mesh.num_faces(), nPoints = mesh.num_points();
	const idxBytes = nFaces * 3 * 4;
	let ptr = dm._malloc(idxBytes);
	decoder.GetTrianglesUInt32Array(mesh, idxBytes, ptr);
	const indices = new Uint32Array(dm.HEAPU32.buffer, ptr, nFaces * 3).slice();
	dm._free(ptr);
	const attrs = {};
	for (const [name, uid] of Object.entries(attrIds)) {
		const a = decoder.GetAttributeByUniqueId(mesh, uid);
		const comps = a.num_components();
		const bytesLen = nPoints * comps * 4;
		ptr = dm._malloc(bytesLen);
		decoder.GetAttributeDataArrayForAllPoints(mesh, a, dm.DT_FLOAT32, bytesLen, ptr);
		attrs[name] = { comps, data: new Float32Array(dm.HEAPF32.buffer, ptr, nPoints * comps).slice() };
		dm._free(ptr);
	}
	dm.destroy(mesh); dm.destroy(buf); dm.destroy(decoder);
	return { indices, attrs, nPoints };
}

// Quita los vértices que ya no usa ningún triángulo y renumera.
function compact(indices, attrs, nPoints) {
	const remap = new Int32Array(nPoints).fill(-1);
	let n = 0;
	for (const i of indices) if (remap[i] < 0) remap[i] = n++;
	const out = {};
	for (const [k, a] of Object.entries(attrs)) {
		const d = new Float32Array(n * a.comps);
		for (let v = 0; v < nPoints; v++) if (remap[v] >= 0) d.set(a.data.subarray(v * a.comps, v * a.comps + a.comps), remap[v] * a.comps);
		out[k] = { comps: a.comps, data: d };
	}
	return { indices: Uint32Array.from(indices, (i) => remap[i]), attrs: out, nPoints: n };
}

(async () => {
	const { json, bin } = readGlb(inPath);
	const dm = await draco3d.createDecoderModule({});
	await MeshoptSimplifier.ready;
	await MeshoptDecoder.ready;
	const chunks = [];
	let size = 0;
	const views = [], accessors = [];
	function addView(bytes, target) {
		while (size % 4) { chunks.push(Buffer.alloc(1)); size++; }
		const v = { buffer: 0, byteOffset: size, byteLength: bytes.byteLength };
		if (target) v.target = target;
		chunks.push(Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength));
		size += bytes.byteLength;
		views.push(v);
		return views.length - 1;
	}
	// Imágenes: se copian tal cual.
	for (const im of json.images || []) {
		if (im.bufferView !== undefined) im.bufferView = addView(viewBytes(json, bin, im.bufferView));
	}
	let before = 0, after = 0;
	for (const m of json.meshes) {
		for (const p of m.primitives) {
			const ext = p.extensions && p.extensions.KHR_draco_mesh_compression;
			let g = ext ? decodeDraco(dm, viewBytes(json, bin, ext.bufferView), ext.attributes) : readPlain(json, bin, p);
			before += g.indices.length / 3;
			const target = Math.min(g.indices.length, TARGET_TRIS * 3);
			if (target < g.indices.length) {
				const [idx] = MeshoptSimplifier.simplify(g.indices, g.attrs.POSITION.data, 3, target, 0.01);
				g = compact(idx, g.attrs, g.nPoints);
			}
			after += g.indices.length / 3;
			p.attributes = {};
			for (const [name, a] of Object.entries(g.attrs)) {
				const acc = { bufferView: addView(a.data, 34962), componentType: 5126, count: g.nPoints, type: ["", "SCALAR", "VEC2", "VEC3", "VEC4"][a.comps] };
				if (name === "POSITION") {
					const mn = [Infinity, Infinity, Infinity], mx = [-Infinity, -Infinity, -Infinity];
					for (let i = 0; i < g.nPoints; i++) for (let c = 0; c < 3; c++) {
						const v = a.data[i * 3 + c]; mn[c] = Math.min(mn[c], v); mx[c] = Math.max(mx[c], v);
					}
					acc.min = mn; acc.max = mx;
				}
				accessors.push(acc);
				p.attributes[name] = accessors.length - 1;
			}
			accessors.push({ bufferView: addView(g.indices, 34963), componentType: 5125, count: g.indices.length, type: "SCALAR" });
			p.indices = accessors.length - 1;
			if (p.extensions) {
				delete p.extensions.KHR_draco_mesh_compression;
				if (!Object.keys(p.extensions).length) delete p.extensions;
			}
		}
	}
	json.bufferViews = views;
	json.accessors = accessors;
	json.buffers = [{ byteLength: size }];
	for (const k of ["extensionsUsed", "extensionsRequired"]) {
		if (json[k]) json[k] = json[k].filter((e) => e !== "KHR_draco_mesh_compression" && e !== "EXT_meshopt_compression" && e !== "KHR_mesh_quantization");
		if (json[k] && !json[k].length) delete json[k];
	}
	let jsonBuf = Buffer.from(JSON.stringify(json), "utf8");
	while (jsonBuf.length % 4) jsonBuf = Buffer.concat([jsonBuf, Buffer.from(" ")]);
	let binBuf = Buffer.concat(chunks);
	while (binBuf.length % 4) binBuf = Buffer.concat([binBuf, Buffer.alloc(1)]);
	const header = Buffer.alloc(12);
	header.write("glTF", 0); header.writeUInt32LE(2, 4); header.writeUInt32LE(12 + 8 + jsonBuf.length + 8 + binBuf.length, 8);
	const ch = (buf, type) => { const h = Buffer.alloc(8); h.writeUInt32LE(buf.length, 0); h.write(type, 4); return Buffer.concat([h, buf]); };
	fs.mkdirSync(path.dirname(outPath), { recursive: true });
	fs.writeFileSync(outPath, Buffer.concat([header, ch(jsonBuf, "JSON"), ch(binBuf, "BIN\0")]));
	console.log(`OK ${path.basename(outPath)}: ${before} -> ${after} triángulos, ${(fs.statSync(outPath).size / 1e6).toFixed(1)} MB`);
})().catch((e) => { console.error("ERROR: " + e.message); process.exit(1); });
