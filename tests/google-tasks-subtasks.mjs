import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

const source = readFileSync(new URL('../Documents/google-tasks-subtasks/Code.gs', import.meta.url), 'utf8');

function load(need, { want = [], fail = {}, pageSize = 2, lists = ['Want', 'PC', 'Need'] } = {}) {
  const store = { Need: structuredClone(need), Want: structuredClone(want), PC: [{ id: 'x', title: 'Costco' }, { id: 'y', title: 'Costco: no' }] };
  const calls = [];
  const logs = [];
  const triggers = [];
  const page = (all, { pageToken = 0 }) => ({
    items: all.slice(pageToken, pageToken + pageSize),
    nextPageToken: pageToken + pageSize < all.length ? pageToken + pageSize : undefined,
  });
  const write = (kind, list, id, change) => {
    if (fail[kind] === id) throw new Error(`${kind} failed`);
    calls.push([kind, id]);
    Object.assign(store[list].find((t) => t.id === id), change);
  };
  const context = vm.createContext({
    console: { log: (m) => logs.push(m) },
    Tasks: {
      Tasklists: { list: (args) => page(lists.map((t) => ({ id: t, title: t })), args) },
      Tasks: {
        list: (list, args) => structuredClone(page(store[list], args)),
        move: (list, id, { parent }) => write('move', list, id, { parent }),
        patch: (body, list, id) => write('patch', list, id, body),
      },
    },
    ScriptApp: {
      getProjectTriggers: () => [...triggers],
      deleteTrigger: (t) => triggers.splice(triggers.indexOf(t), 1),
      newTrigger: (name) => ({ timeBased: () => ({ everyMinutes: (m) => ({ create: () => triggers.push({ m, getHandlerFunction: () => name }) }) }) }),
    },
  });
  vm.runInContext(source, context);
  return { ...context, store, calls, logs, triggers, get: (id) => store.Need.find((t) => t.id === id) };
}

const need = [
  { id: 'costco', title: 'Costco' },
  { id: 'groceries', title: 'Groceries ' },
  { id: 'soda', title: 'Soda', parent: 'groceries' },
  { id: 'towels', title: 'Costco: paper towels' },
  { id: 'fruit', title: 'groceries:Fruit: frozen' },
];

test('files tasks under their category, across pages', () => {
  const s = load(need);
  s.fileSubtasks();
  assert.deepEqual(s.get('towels'), { id: 'towels', title: 'paper towels', parent: 'costco' });
  assert.deepEqual(s.get('fruit'), { id: 'fruit', title: 'Fruit: frozen', parent: 'groceries' });
  assert.equal(s.calls.length, 4);
});

test('a second run changes nothing', () => {
  const s = load(need);
  s.fileSubtasks();
  s.calls.length = 0;
  s.fileSubtasks();
  assert.deepEqual(s.calls, []);
});

test('leaves unmatched, empty and parent tasks alone', () => {
  const tasks = [
    { id: 'costco', title: 'Costco' },
    { id: 'a', title: 'Target: soap' },
    { id: 'b', title: 'Costco:' },
    { id: 'c', title: 'Costco run' },
    { id: 'd', title: 'Costco: party' },
    { id: 'e', title: 'cake', parent: 'd' },
    { id: 'f', title: '' },
    { id: 'g', title: ': x' },
  ];
  const s = load(tasks);
  s.fileSubtasks();
  assert.deepEqual(s.store.Need, tasks);
});

test('the longest matching category wins', () => {
  const s = load([{ id: '1', title: 'Shop' }, { id: '2', title: 'Shop: East' }, { id: '3', title: 'Shop: East: tea' }, { id: '4', title: 'sub', parent: '2' }]);
  s.fileSubtasks();
  assert.deepEqual(s.get('3'), { id: '3', title: 'tea', parent: '2' });
});

test('only touches Need and Want', () => {
  const s = load(need, { want: [{ id: 'w', title: 'Bar' }, { id: 'v', title: 'Bar: glass' }] });
  s.fileSubtasks();
  assert.equal(s.store.Want[1].parent, 'w');
  assert.equal(s.store.PC[1].title, 'Costco: no');
});

test('a failed move keeps the title, reports the error and does not block others', () => {
  const s = load(need, { fail: { move: 'towels' } });
  assert.throws(() => s.fileSubtasks(), /paper towels.*move failed/);
  assert.equal(s.get('towels').title, 'Costco: paper towels');
  assert.equal(s.get('fruit').parent, 'groceries');
});

test('a failed rename is finished by the next run', () => {
  const fail = { patch: 'towels' };
  const s = load(need, { fail });
  assert.throws(() => s.fileSubtasks(), /patch failed/);
  delete fail.patch;
  s.fileSubtasks();
  assert.deepEqual(s.get('towels'), { id: 'towels', title: 'paper towels', parent: 'costco' });
});

test('a missing list is an error', () => {
  assert.throws(() => load(need, { lists: ['Need'] }).fileSubtasks(), /No task list named "Want"/);
});

test('preview writes nothing', () => {
  const s = load(need);
  s.preview();
  assert.deepEqual(s.calls, []);
  assert.equal(s.logs.at(-1), '2 task(s) to change');
});

test('setup twice leaves one trigger', () => {
  const s = load(need);
  s.setup();
  s.setup();
  assert.equal(s.triggers.length, 1);
  assert.equal(s.triggers[0].m, 5);
});
