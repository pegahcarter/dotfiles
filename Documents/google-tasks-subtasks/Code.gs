const LISTS = ['Need', 'Want'];
const INTERVAL_MINUTES = 5;

/** Run once by hand. Replaces any existing trigger, so it is safe to run again. */
function setup() {
  ScriptApp.getProjectTriggers()
    .filter((t) => t.getHandlerFunction() === 'fileSubtasks')
    .forEach((t) => ScriptApp.deleteTrigger(t));
  ScriptApp.newTrigger('fileSubtasks').timeBased().everyMinutes(INTERVAL_MINUTES).create();
}

/** Logs what fileSubtasks would change, without changing anything. */
function preview() {
  const changes = targetLists().flatMap((list) => plan(listOpenTasks(list.id)));
  changes.forEach(({ task, category, title }) =>
    console.log(`"${task.title}" -> "${title}" under "${category.title}"`));
  console.log(`${changes.length} task(s) to change`);
}

/** Moves each "Category: item" task under its category and renames it to "item". */
function fileSubtasks() {
  const errors = [];
  for (const list of targetLists()) {
    for (const { task, category, title } of plan(listOpenTasks(list.id))) {
      try {
        // Move before renaming: if the move fails, the title still names the category.
        if (!task.parent) Tasks.Tasks.move(list.id, task.id, { parent: category.id });
        Tasks.Tasks.patch({ title }, list.id, task.id);
      } catch (e) {
        errors.push(`"${task.title}": ${e.message}`);
      }
    }
  }
  // An uncaught error is what makes Apps Script send its failure email.
  if (errors.length) throw new Error(errors.join('\n'));
}

function plan(tasks) {
  const categories = tasks.filter((t) => !t.parent);
  const parentIds = new Set(tasks.map((t) => t.parent).filter(Boolean));

  return tasks.flatMap((task) => {
    // Tasks nest one level deep, so a task with subtasks can't become one.
    if (parentIds.has(task.id)) return [];
    // A subtask still carrying its prefix was moved by a run that failed to rename it.
    const candidates = task.parent ? categories.filter((c) => c.id === task.parent) : categories;
    const category = candidates
      .filter((c) => c.id !== task.id && itemTitle(task, c))
      .sort((a, b) => b.title.length - a.title.length)[0];
    return category ? [{ task, category, title: itemTitle(task, category) }] : [];
  });
}

/** The text after "<category>:", or '' when the task isn't for that category. */
function itemTitle(task, category) {
  const prefix = `${(category.title || '').trim().toLowerCase()}:`;
  const title = (task.title || '').trim();
  return prefix !== ':' && title.toLowerCase().startsWith(prefix)
    ? title.slice(prefix.length).trim()
    : '';
}

function targetLists() {
  const lists = pages((args) => Tasks.Tasklists.list(args));
  return LISTS.map((name) => {
    const list = lists.find((l) => l.title.trim() === name);
    if (!list) throw new Error(`No task list named "${name}"`);
    return list;
  });
}

function listOpenTasks(listId) {
  return pages((args) => Tasks.Tasks.list(listId, { ...args, showCompleted: false }));
}

function pages(fetchPage, pageToken) {
  const page = fetchPage({ maxResults: 100, pageToken });
  const items = page.items || [];
  return page.nextPageToken ? [...items, ...pages(fetchPage, page.nextPageToken)] : items;
}
