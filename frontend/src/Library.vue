<script setup lang="ts">
import { ref, reactive } from "vue";
import { useRoute, useRouter } from "vue-router";
import {
  api,
  useAuth,
  levels,
  langs,
  verdicts,
  percent,
  modes,
  repeat,
  date,
  ask,
  confirmAction,
  upload,
  download,
} from "./api";
import { ElMessage } from "element-plus";
const route = useRoute(),
  router = useRouter(),
  auth = useAuth(),
  path = route.path,
  id = route.params.id,
  edit = path.includes("/edit"),
  isProblem = path.startsWith("/problems"),
  admin = auth.me?.role === 2;
const data = ref<any>({}),
  tags = ref<any[]>([]),
  cases = ref<any[]>([]),
  target = ref(""),
  tips = ref<any[]>([]),
  text = ref(""),
  lang = ref(1),
  code = ref(""),
  busy = ref(false),
  error = ref(""),
  report = ref<any>();
const kind = String(route.query.kind || "PRACTICE"),
  cid = Number(route.query.cid) || undefined;
const q = reactive<any>({
  ...route.query,
  page: Number(route.query.page || 1),
  tagIds: route.query.tagIds ? [route.query.tagIds].flat().map(Number) : [],
});
const draft = reactive<any>({
  title: "",
  statement: "",
  inputFormat: "",
  outputFormat: "",
  constraints: "",
  samples: [{ input: "", output: "" }],
  timeMs: 2000,
  memoryMb: 512,
  tagIds: [],
  difficulty: 1,
  isPublic: false,
});
const fields: Record<string, string> = {
  title: "题名",
  statement: "题目描述",
  inputFormat: "输入格式",
  outputFormat: "输出格式",
  constraints: "数据范围",
};
function search(page = 1) {
  router.push({ path, query: { ...q, page } });
}
let poll = repeat(async () => {
  if (id && !isProblem && [6, 7].includes(data.value.status)) await load();
  else clearInterval(poll);
}, 2000);
async function load() {
  try {
    if (isProblem) tags.value = await api("tags");
    if (edit && !id) return;
    data.value = await api(
      cid && id && isProblem
        ? "contests/" + cid + "/problems/" + id
        : path === "/makeups"
          ? "me/makeups"
          : path.slice(1),
      "get",
      id ? {} : q,
    );
    if (isProblem && id) {
      if (edit) {
        for (const k of Object.keys(draft)) draft[k] = data.value[k];
        draft.isPublic = !!draft.isPublic;
      } else {
        if (!cid)
          tips.value = (await api("problems/" + id + "/tutorials")).items;
        if (cid) {
          const allowed = (await api("contests/" + cid)).languages;
          lang.value = allowed.includes(1) ? 1 : allowed[0];
          data.value.languages = allowed;
        }
      }
    }
  } catch (e: any) {
    error.value = e.response?.data?.message || "加载失败";
  }
}
load();
async function save() {
  busy.value = true;
  try {
    const d = await api(
      id ? "problems/" + id : "problems",
      id ? "put" : "post",
      draft,
    );
    router.push("/problems/" + d.id);
  } finally {
    busy.value = false;
  }
}
async function openCases(pid?: any) {
  const v = pid || (await ask("输入题号"));
  target.value = "problems/" + v + "/cases";
  cases.value = await api(target.value);
  if (!cases.value.length) cases.value.push({ input: "", output: "" });
}
async function saveCases() {
  await api(target.value, "put", {
    cases: cases.value.map((x, i) => ({ ...x, seq: i + 1 })),
  });
  target.value = "";
  ElMessage.success("隐藏测试点已保存");
  load();
}
async function renameTag(t: any) {
  await api("tags/" + t.id, "put", { title: await ask("新标签名") });
  load();
}
async function delTag(t: any) {
  await confirmAction("确定删除标签 " + t.title + "？");
  await api("tags/" + t.id, "delete");
  load();
}
async function manageTip(t: any, remove = false) {
  if (remove) await confirmAction("确定删除这篇题解？");
  await api(
    "tutorials/" + t.id,
    remove ? "delete" : "put",
    remove ? {} : { body: await ask("填写新题解") },
  );
  load();
}
async function addTag() {
  await api("tags", "post", { title: await ask("标签名称") });
  load();
}
async function remove() {
  await confirmAction("确认下架该题目？");
  await api("problems/" + id, "delete");
  router.push("/problems");
}
async function tutorial() {
  await api("problems/" + id + "/tutorials", "post", { body: text.value });
  text.value = "";
  load();
}
async function send() {
  busy.value = true;
  try {
    const r = await api("submissions", "post", {
      requestId: crypto.randomUUID(),
      problemId: Number(id),
      contestId: cid,
      kind,
      lang: lang.value,
      source: code.value,
    });
    router.push("/submissions/" + r.id);
  } finally {
    busy.value = false;
  }
}
async function copy(v: string) {
  await navigator.clipboard.writeText(v);
  ElMessage.success("已复制");
}
async function source() {
  code.value = (await api("submissions/" + id + "/source")).source;
}
async function rejudge() {
  await api("submissions/" + id + "/rejudge", "post", {
    reason: await ask("重测原因"),
  });
  location.reload();
}
async function imported(e: Event) {
  const f = (e.target as HTMLInputElement).files?.[0];
  if (f) {
    report.value = await upload("problems/import", f);
    load();
  }
}
async function exportZip() {
  await download("problems/export", "problems.zip", {
    ids: (await ask("输入题号，以英文逗号分隔")).split(","),
    includeCases: true,
  });
}
</script>
<template>
  <el-alert v-if="error" :title="error" type="error" :closable="false" />
  <div v-else-if="edit" class="box">
    <h1>{{ id ? "编辑题目" : "新建题目" }}</h1>
    <p>先保存私有题，管理员添加隐藏测试点后可公开。产生提交后内容锁定。</p>
    <el-form label-position="top"
      ><el-form-item v-for="(label, key) in fields" :key="key" :label="label"
        ><el-input
          v-model="draft[key]"
          :type="key === 'title' ? 'text' : 'textarea'"
          :rows="key === 'statement' ? 5 : 2"
      /></el-form-item>
      <div class="line">
        <el-select v-model="draft.difficulty"
          ><el-option
            v-for="i in 3"
            :key="i"
            :value="i"
            :label="levels[i]" /></el-select
        ><el-select v-model="draft.tagIds" multiple placeholder="算法标签"
          ><el-option
            v-for="t in tags"
            :key="t.id"
            :value="t.id"
            :label="t.title" /></el-select
        >时间 ms<el-input-number
          v-model="draft.timeMs"
          :min="1"
          :max="10000"
        />内存 MB<el-input-number
          v-model="draft.memoryMb"
          :min="16"
          :max="1024"
        /><el-checkbox v-model="draft.isPublic" :disabled="!id"
          >公开</el-checkbox
        >
      </div>
      <h3>公开样例</h3>
      <div class="line" v-for="(s, i) in draft.samples" :key="i">
        <el-input
          type="textarea"
          v-model="s.input"
          placeholder="输入"
        /><el-input
          type="textarea"
          v-model="s.output"
          placeholder="输出"
        /><el-button @click="draft.samples.splice(i, 1)">移除</el-button>
      </div>
      <br />
      <div class="line">
        <el-button @click="draft.samples.push({ input: '', output: '' })"
          >添加样例</el-button
        ><el-button type="primary" :loading="busy" @click="save"
          >保存题目</el-button
        >
      </div></el-form
    >
  </div>
  <template v-else-if="path === '/problems'">
    <div class="hero">
      <small>PROBLEM SET</small>
      <h1>算法题库</h1>
      <p>共 {{ data.total || 0 }} 道题目 · 选择一道题，开始今天的训练。</p>
      <div class="line">
        <el-button v-if="auth.me" @click="router.push('/problems/edit')"
          >＋ 新建题目</el-button
        ><el-button v-else @click="router.push('/login')">登录后提交</el-button>
      </div>
    </div>
    <div class="box">
      <div class="line">
        <el-input
          v-model="q.keyword"
          clearable
          placeholder="搜索题名"
          @keyup.enter="search()"
        /><el-select v-model="q.difficulty" clearable placeholder="全部难度"
          ><el-option
            v-for="i in 3"
            :key="i"
            :label="levels[i]"
            :value="String(i)" /></el-select
        ><el-select multiple collapse-tags v-model="q.tagIds" placeholder="标签"
          ><el-option
            v-for="t in tags"
            :key="t.id"
            :label="t.title"
            :value="t.id" /></el-select
        ><el-select v-model="q.passed" clearable placeholder="做题状态"
          ><el-option label="已通过" value="true" /><el-option
            label="未通过"
            value="false" /></el-select
        ><el-input
          v-model="q.creatorId"
          placeholder="作者 ID"
          clearable
        /><el-button type="primary" @click="search()">筛选</el-button
        ><router-link to="/problems">重置</router-link>
      </div>
      <el-table
        :data="data.items"
        empty-text="暂无符合条件的题目"
        @sort-change="
          (s: any) => {
            q.sort = s.prop;
            q.order = s.order === 'descending' ? 'desc' : 'asc';
            search();
          }
        "
        ><el-table-column
          prop="id"
          label="题号"
          sortable="custom"
          width="95"
        /><el-table-column label="题目" min-width="180"
          ><template #default="{ row }"
            ><router-link :to="'/problems/' + row.id"
              ><b>{{ row.passed ? "✓ " : "" }}{{ row.title }}</b></router-link
            >
            <small v-if="!row.isPublic">私有</small><br /><small>{{
              row.tags
            }}</small></template
          ></el-table-column
        ><el-table-column prop="difficulty" label="难度" sortable="custom"
          ><template #default="{ row }"
            ><el-tag
              :type="
                row.difficulty === 1
                  ? 'success'
                  : row.difficulty === 2
                    ? 'warning'
                    : 'danger'
              "
              >{{ levels[row.difficulty] }}</el-tag
            ></template
          ></el-table-column
        ><el-table-column
          prop="submitCount"
          label="提交数"
          sortable="custom"
        /><el-table-column prop="passRate" label="通过率" sortable="custom"
          ><template #default="{ row }">{{
            percent(row.passRate)
          }}</template></el-table-column
        ></el-table
      >
    </div>
    <div v-if="admin" class="box">
      <h2>题库管理</h2>
      <p>
        <el-tag
          v-for="t in tags"
          :key="t.id"
          closable
          @close="delTag(t)"
          @click="renameTag(t)"
          >{{ t.title }}</el-tag
        >
      </p>
      <div class="line">
        <el-button @click="openCases()">按题号维护隐藏点</el-button
        ><el-button @click="addTag">新建标签</el-button
        ><el-button @click="download('problems/import', 'template.zip')"
          >题包模板</el-button
        ><el-button @click="exportZip">导出题包</el-button
        ><input type="file" accept=".zip" @change="imported" />
      </div>
      <p v-if="report">导入成功 {{ report.successCount }} 条</p>
      <p v-for="r in report?.errors" :key="r.row">
        第 {{ r.row }} 行 · {{ r.reason }}
      </p>
    </div>
  </template>
  <template v-else-if="isProblem && id"
    ><div class="spread">
      <h1>{{ id }}. {{ data.title }}</h1>
      <div class="line">
        <router-link v-if="auth.me" :to="'/stats/problems/' + id"
          >题目统计</router-link
        ><router-link
          v-if="auth.me && auth.me.id === data.creatorId"
          :to="'/problems/edit/' + id"
          >编辑</router-link
        ><a v-if="admin" @click="openCases(id)">隐藏用例</a
        ><a
          v-if="auth.me && (admin || auth.me.id === data.creatorId)"
          @click="remove"
          >下架</a
        >
      </div>
    </div>
    <div class="split">
      <div class="box">
        <el-tag>{{ levels[data.difficulty] }}</el-tag>　{{ data.timeMs }} ms　{{
          data.memoryMb
        }}
        MB
        <template v-for="(label, k) in fields" :key="k"
          ><template v-if="k !== 'title' && data[k]"
            ><h3>{{ label }}</h3>
            <div class="prose">{{ data[k] }}</div></template
          ></template
        >
        <div v-for="(s, i) in data.samples" :key="i">
          <h3>
            样例 {{ Number(i) + 1 }}　<a @click="copy(s.input)">复制输入</a>
          </h3>
          输入
          <pre>{{ s.input }}</pre>
          输出
          <pre>{{ s.output }}</pre>
        </div>
      </div>
      <div class="box">
        <div class="spread">
          <h2>{{ modes[kind] }}提交 {{ cid ? "· #" + cid : "" }}</h2>
          <el-select v-model="lang" style="width: 145px"
            ><el-option
              v-for="(v, i) in langs"
              :key="i"
              :label="v"
              :value="i"
              :disabled="data.languages && !data.languages.includes(i)"
          /></el-select>
        </div>
        <el-input
          class="code"
          v-model="code"
          type="textarea"
          :rows="19"
          spellcheck="false"
          :placeholder="
            lang === 1 ? '// Java 入口类为 Main，不使用包名' : '在此输入源代码'
          "
        />
        <p v-if="!auth.me"><router-link to="/login">登录后提交</router-link></p>
        <p v-else-if="!data.canSubmit">等待管理员配置隐藏测试点。</p>
        <p v-else>源码仅本人可见 · 最大 64 KiB</p>
        <div class="line">
          <el-button
            type="primary"
            :loading="busy"
            :disabled="!code.trim() || !data.canSubmit"
            @click="send"
            >提交评测</el-button
          ><router-link v-if="cid" :to="'/contests/' + cid"
            >返回竞赛</router-link
          ><router-link v-if="cid" :to="'/problems/' + id"
            >切换为练习</router-link
          >
        </div>
      </div>
    </div>
    <div v-if="!cid" class="box">
      <h2>题解</h2>
      <div v-for="x in tips" :key="x.id">
        <small>#{{ x.creator }} · {{ date(x.publishTime) }}</small>
        <p class="prose">{{ x.body }}</p>
        <div class="line">
          <a v-if="auth.me?.id === x.creator" @click="manageTip(x)">编辑</a
          ><a
            v-if="admin || auth.me?.id === x.creator"
            @click="manageTip(x, true)"
            >删除</a
          >
        </div>
      </div>
      <template v-if="auth.me"
        ><el-input
          v-model="text"
          type="textarea"
          placeholder="分享解题思路"
        /><br /><br /><el-button :disabled="!text.trim()" @click="tutorial"
          >发表题解</el-button
        ></template
      >
    </div></template
  >
  <div v-else-if="path === '/makeups'" class="box">
    <h1>赛后补题</h1>
    <p>
      已完成 {{ data.doneCount }} / {{ data.requiredCount }}　{{
        percent(data.rate)
      }}
    </p>
    <el-table :data="data.items"
      ><el-table-column prop="contestId" label="比赛" /><el-table-column
        label="题目"
        ><template #default="{ row }"
          ><router-link
            :to="
              '/problems/' + row.problemId + '?kind=MAKEUP&cid=' + row.contestId
            "
            >{{ row.title }}</router-link
          ></template
        ></el-table-column
      ><el-table-column label="状态"
        ><template #default="{ row }">{{
          row.done ? "已完成" : "待补题"
        }}</template></el-table-column
      ></el-table
    >
  </div>
  <div v-else-if="!id" class="box">
    <h1>提交记录</h1>
    <div class="line">
      <el-input v-model="q.problemId" clearable placeholder="题号" /><el-input
        v-model="q.contestId"
        clearable
        placeholder="比赛编号"
      /><el-select v-model="q.status" clearable placeholder="评测结果"
        ><el-option
          v-for="(v, i) in verdicts"
          :key="i"
          :label="v"
          :value="String(i)" /></el-select
      ><el-button @click="search()">查询</el-button>
    </div>
    <el-table :data="data.items"
      ><el-table-column label="提交" width="100"
        ><template #default="{ row }"
          ><router-link :to="'/submissions/' + row.id"
            >#{{ row.id }}</router-link
          ></template
        ></el-table-column
      ><el-table-column prop="problemId" label="题号" /><el-table-column
        label="模式"
        ><template #default="{ row }">{{
          modes[row.kind]
        }}</template></el-table-column
      ><el-table-column label="语言"
        ><template #default="{ row }">{{
          langs[row.lang]
        }}</template></el-table-column
      ><el-table-column label="评测结果"
        ><template #default="{ row }"
          ><router-link :to="'/submissions/' + row.id">{{
            verdicts[row.status]
          }}</router-link></template
        ></el-table-column
      ><el-table-column label="时间" width="190"
        ><template #default="{ row }">{{
          date(row.submitTime)
        }}</template></el-table-column
      ></el-table
    >
  </div>
  <div v-else class="box">
    <small>提交 #{{ id }} · 版本 {{ data.versionNo }}</small>
    <h1>{{ verdicts[data.status] }}</h1>
    <p>
      {{ modes[data.kind] }} · {{ langs[data.lang] }} ·
      {{ date(data.submitTime) }}
    </p>
    <p>{{ data.timeMs ?? "—" }} ms　{{ data.memoryKb ?? "—" }} KB</p>
    <p>{{ data.diagnostic }}</p>
    <p v-if="data.status === 6">
      等待隔离评测节点领取任务。节点未连接或队列暂停时将继续排队。
    </p>
    <div class="line">
      <router-link :to="'/problems/' + data.problemId"
        >题目 #{{ data.problemId }}</router-link
      ><el-button v-if="auth.me.id === data.userId" @click="source"
        >查看源码</el-button
      ><el-button v-if="admin" @click="rejudge">重测</el-button>
    </div>
    <pre v-if="code">{{ code }}</pre>
  </div>
  <el-pagination
    v-if="!id && data.total > 20"
    :current-page="q.page"
    :total="data.total"
    :page-size="20"
    @current-change="search"
  />
  <el-dialog :model-value="!!target" title="隐藏测试点" @close="target = ''"
    ><div v-for="(s, i) in cases" :key="i">
      <h3>测试点 {{ i + 1 }}　<a @click="cases.splice(i, 1)">移除</a></h3>
      <div class="split">
        <el-input
          type="textarea"
          v-model="s.input"
          placeholder="输入"
        /><el-input type="textarea" v-model="s.output" placeholder="输出" />
      </div>
    </div>
    <br />
    <div class="line">
      <el-button @click="cases.push({})">新增测试点</el-button
      ><el-button type="primary" @click="saveCases">保存全部</el-button>
    </div></el-dialog
  >
</template>
