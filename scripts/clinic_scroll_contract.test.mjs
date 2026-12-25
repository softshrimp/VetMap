import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const read = path => readFileSync(root + path, 'utf8');
const row = read('VetMap/Views/Clinics/ClinicListRowView.swift');
const list = read('VetMap/Views/Clinics/ClinicListView.swift');

test('detail-card labels do not install gestures that compete with vertical scrolling', () => {
  assert.doesNotMatch(row, /\.(?:pressScale|gesture|simultaneousGesture|highPriorityGesture)\s*\(/);
  assert.doesNotMatch(row, /DragGesture|scrollDisabled/);
});

test('detail mode still uses the fixed card inside the shared native button', () => {
  assert.match(list, /case \.detail:[\s\S]*?clinicButton\(clinic\)\s*\{\s*ClinicListRowView\(clinic: clinic\)/);
  assert.match(list, /Button\s*\{\s*clinicForDetail = clinic\s*\}\s*label:\s*\{\s*label\(\)\s*\}/);
  assert.match(list, /\.buttonStyle\(\.plain\)/);
});

test('all three browse modes and the vertical scroll container remain available', () => {
  for (const mode of ['list', 'grid', 'detail']) assert.ok(list.includes('case .' + mode + ':'));
  assert.match(list, /private var clinicListContent: some View\s*\{\s*ScrollView\s*\{/);
  assert.ok(list.includes('ClinicSlimRow(clinic: clinic)'));
  assert.ok(list.includes('ClinicGridCard(clinic: clinic)'));
});

test('detail-card appearance and data remain unchanged', () => {
  assert.ok(row.includes('Text(clinic.name)'));
  assert.ok(row.includes('Text(clinic.address)'));
  assert.ok(row.includes('ClinicAvailabilityBadge(clinic: clinic)'));
  assert.ok(row.includes('.padding(14)'));
  assert.ok(row.includes('.appCard()'));
});

