// Jai LeetCode 前端（模仿 LeetCode 的界面与交互）
const app = document.getElementById('app');
const brand = document.getElementById('brand');
const navProblems = document.getElementById('nav-problems');

let problems = [];
let currentProblem = null;
let editor = null;

// ---------------------------------------------------------------------------
// 渲染工具
// ---------------------------------------------------------------------------
function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function escapeHtml(s) {
  return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

// ---------------------------------------------------------------------------
// 题目列表页
// ---------------------------------------------------------------------------
async function showProblemList() {
  currentProblem = null;
  editor = null;
  navProblems.classList.add('active');

  const resp = await fetch('/api/problems');
  const data = await resp.json();
  problems = data.problems || [];

  app.innerHTML = '';
  const wrap = el('div', 'problem-list');
  wrap.appendChild(el('h1', null, '题库'));

  const table = el('table', 'problems');
  const thead = el('thead');
  const hr = el('tr');
  ['状态', '题目', '难度'].forEach(h => hr.appendChild(el('th', null, h)));
  thead.appendChild(hr);
  table.appendChild(thead);

  const tbody = el('tbody');
  problems.forEach(p => {
    const tr = el('tr');
    const tdStatus = el('td');
    tdStatus.appendChild(el('span', 'solved-mark', p.solved ? '✓' : ''));
    const tdTitle = el('td');
    tdTitle.appendChild(el('span', 'prob-title', `${p.id}. ${p.title}`));
    const tdDiff = el('td');
    tdDiff.appendChild(el('span', `badge ${p.difficulty}`, p.difficulty));
    tr.appendChild(tdStatus);
    tr.appendChild(tdTitle);
    tr.appendChild(tdDiff);
    tr.addEventListener('click', () => showProblemDetail(p.id));
    tbody.appendChild(tr);
  });
  table.appendChild(tbody);
  wrap.appendChild(table);
  app.appendChild(wrap);
}

// ---------------------------------------------------------------------------
// 题目详情页
// ---------------------------------------------------------------------------
async function showProblemDetail(id) {
  navProblems.classList.add('active');
  const resp = await fetch(`/api/problem?id=${id}`);
  const p = await resp.json();
  currentProblem = p;

  app.innerHTML = '';
  const detail = el('div', 'detail');

  // 左栏：题目描述
  const left = el('div', 'pane');
  const leftHead = el('div', 'pane-head');
  const back = el('a', 'back-link', '← 返回题库');
  back.addEventListener('click', showProblemList);
  left.appendChild(back);
  leftHead.appendChild(el('h2', null, `${p.id}. ${p.title}`));
  leftHead.appendChild(el('span', `badge ${p.difficulty}`, p.difficulty));
  left.appendChild(leftHead);

  const leftBody = el('div', 'pane-body');
  const desc = el('div', 'desc', p.description);
  leftBody.appendChild(desc);

  leftBody.appendChild(el('div', 'section-title', '示例'));
  (p.examples || []).forEach(ex => {
    const box = el('div', 'example-box');
    const io = el('div', 'io');
    io.appendChild(el('span', 'label', '输入:'));
    io.appendChild(document.createTextNode(ex.input));
    box.appendChild(io);
    const oo = el('div', 'io');
    oo.appendChild(el('span', 'label', '输出:'));
    oo.appendChild(document.createTextNode(ex.output));
    box.appendChild(oo);
    if (ex.explanation) box.appendChild(el('div', 'expl', '解释: ' + ex.explanation));
    leftBody.appendChild(box);
  });

  leftBody.appendChild(el('div', 'section-title', '约束'));
  const ul = el('ul', 'constraints');
  (p.constraints || []).forEach(c => ul.appendChild(el('li', null, c)));
  leftBody.appendChild(ul);

  left.appendChild(leftBody);
  detail.appendChild(left);

  // 右栏：编辑器 + 结果
  const right = el('div', 'pane');
  const toolbar = el('div', 'editor-toolbar');
  toolbar.appendChild(el('span', 'lang-tag', 'Jai'));
  const btnWrap = el('div', 'editor-buttons');
  const runBtn = el('button', 'btn btn-run', '运行');
  const submitBtn = el('button', 'btn btn-submit', '提交');
  runBtn.addEventListener('click', () => submit(false));
  submitBtn.addEventListener('click', () => submit(true));
  btnWrap.appendChild(runBtn);
  btnWrap.appendChild(submitBtn);
  toolbar.appendChild(btnWrap);
  right.appendChild(toolbar);

  const editorWrap = el('div', 'editor-wrap');
  const gutter = el('div', 'editor-gutter');
  const ta = el('textarea');
  ta.id = 'editor';
  ta.spellcheck = false;
  ta.value = p.starter_code || '';
  editorWrap.appendChild(gutter);
  editorWrap.appendChild(ta);
  right.appendChild(editorWrap);
  editor = ta;
  updateGutter(gutter, ta);
  ta.addEventListener('input', () => updateGutter(gutter, ta));
  ta.addEventListener('scroll', () => { gutter.scrollTop = ta.scrollTop; });
  ta.addEventListener('keydown', onEditorKeydown);

  detail.appendChild(right);
  app.appendChild(detail);

  // 结果面板
  const results = el('div', 'results');
  results.id = 'results';
  results.style.display = 'none';
  app.appendChild(results);
}

// 行号 / 缩进
function updateGutter(gutter, ta) {
  const lines = ta.value.split('\n').length;
  let s = '';
  for (let i = 1; i <= lines; i++) s += i + '\n';
  gutter.textContent = s;
}

function onEditorKeydown(e) {
  if (e.key === 'Tab') {
    e.preventDefault();
    const ta = e.target;
    const start = ta.selectionStart, end = ta.selectionEnd;
    ta.value = ta.value.slice(0, start) + '    ' + ta.value.slice(end);
    ta.selectionStart = ta.selectionEnd = start + 4;
    ta.dispatchEvent(new Event('input'));
  }
}

// ---------------------------------------------------------------------------
// 提交 / 运行
// ---------------------------------------------------------------------------
async function submit(isSubmit) {
  if (!currentProblem) return;
  const results = document.getElementById('results');
  results.style.display = 'block';
  results.innerHTML = '';

  const head = el('div', 'results-head');
  head.appendChild(el('span', 'verdict', '判题中…'));
  results.appendChild(head);
  const body = el('div', 'results-body');
  results.appendChild(body);

  try {
    const resp = await fetch('/api/judge', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ problem_id: currentProblem.id, code: editor.value })
    });
    const r = await resp.json();
    renderJudgeResult(results, head, body, r, isSubmit);
  } catch (err) {
    head.innerHTML = '';
    head.appendChild(el('span', 'verdict compile', '请求失败'));
    body.innerHTML = '';
    body.appendChild(el('div', 'compile-error', String(err)));
  }
}

function renderJudgeResult(results, head, body, r, isSubmit) {
  head.innerHTML = '';
  if (r.status === 'compile_error') {
    head.appendChild(el('span', 'verdict compile', '编译错误'));
    body.innerHTML = '';
    body.appendChild(el('div', 'compile-error', r.error || '未知编译错误'));
    return;
  }

  const accepted = !!r.all_pass;
  head.appendChild(el('span', `verdict ${accepted ? 'accepted' : 'wrong'}`,
    accepted ? '✓ Accepted' : '✗ Wrong Answer'));

  const summary = el('span', null, `（${(r.results || []).filter(x => x.pass).length}/${(r.results || []).length} 个用例通过）`);
  summary.style.color = 'var(--text-dim)';
  summary.style.fontSize = '13px';
  head.appendChild(summary);

  body.innerHTML = '';
  (r.results || []).forEach((c, i) => {
    const box = el('div', `case ${c.pass ? 'pass' : 'fail'}`);
    box.appendChild(el('div', 'row', `用例 ${i + 1}  ${c.pass ? '✓ 通过' : '✗ 未通过'}`));
    box.appendChild(el('div', 'row', `输入: ${c.input}`));
    box.appendChild(el('div', 'row', `期望: ${c.expected}`));
    box.appendChild(el('div', 'row', `实际: ${c.actual || '（空）'}`));
    body.appendChild(box);
  });
}

// ---------------------------------------------------------------------------
// 初始化
// ---------------------------------------------------------------------------
brand.addEventListener('click', showProblemList);
navProblems.addEventListener('click', showProblemList);
showProblemList();
