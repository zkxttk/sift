<script setup lang="ts">
import { ref, reactive, computed } from "vue";
import {
  api,
  useAuth,
  langs,
  ask,
  date,
  repeat,
  download,
  confirmAction,
} from "./api";
import { useRoute, useRouter } from "vue-router";
const route = useRoute(),
  router = useRouter(),
  auth = useAuth(),
  path = route.path.slice(1),
  id = route.params.id,
  edit = path.includes("edit"),
  admin = auth.me.role === 2;
const data = ref<any>({}),
  board = ref<any>(),
  reg = ref<any[]>([]),
  problems = ref<any[]>([]),
  entries = ref<any[]>([]),
  keyword = ref(""),
  page = ref(1),
  err = ref(""),
  teams = ref<any[]>([]),
  now = ref(Date.now()),
  tab = ref("board"),
  busy = ref(false);
const f = reactive<any>({
  title: "",
  description: "",
  visibility: "PUBLIC",
  groupId: null,
  languages: [0, 1, 2],
  problems: [],
  frozenTime: 0,
  makeupOpen: false,
  registerBeginTime: null,
  registerEndTime: null,
  contestBeginTime: null,
  contestEndTime: null,
});
const times: Record<string, string> = {
  registerBeginTime: "开始报名",
  registerEndTime: "报名截止",
  contestBeginTime: "开赛时间",
  contestEndTime: "结束时间",
};
const names: Record<string, string> = {
  DRAFT: "草稿",
  UPCOMING: "未开放",
  REGISTERING: "报名中",
  WAITING: "等待开赛",
  RUNNING: "进行中",
  ENDED: "已结束",
  ARCHIVED: "已归档",
  CANCELLED: "已取消",
  APPROVED: "已通过",
  PENDING: "待审核",
  REJECTED: "已拒绝",
  INVITED: "已邀请",
  INVALID: "成绩无效",
};
const owner = computed(() => auth.me.id === data.value.creatorId);
async function search() {
  entries.value = (
    await api("problems", "get", { keyword: keyword.value, size: 100 })
  ).items.filter((p: any) => p.isPublic || p.creatorId === auth.me.id);
}
async function load() {
  try {
    if (edit) {
      await search();
      teams.value = (await api("teams", "get", { size: 100 })).items.filter(
        (t: any) => t.captainId === auth.me.id || t.id === auth.me.groupId,
      );
      if (id) {
        const d = await api("contests/" + id);
        for (const k in f) f[k] = d[k];
        for (const k in times)
          f[k] = new Date(f[k].endsWith("Z") ? f[k] : f[k] + "Z");
      }
      return;
    }
    data.value = await api(path, "get", {
      page: page.value,
      keyword: keyword.value,
    });
    if (!id) return;
    const d = data.value;
    if (d.captain || owner.value || admin)
      reg.value = (
        await api(path + "/registrations", "get", { size: 100 })
      ).items;
    if (!["DRAFT", "CANCELLED"].includes(d.phase))
      board.value = await api(path + "/board");
    if (
      d.myState === "APPROVED" &&
      ["RUNNING", "ENDED", "ARCHIVED"].includes(d.phase)
    )
      problems.value = (
        await api(path + "/problems", "get", { size: 100 })
      ).items;
  } catch (e: any) {
    err.value = e.response?.data?.message || "无法读取比赛";
  }
}
load();
repeat(() => (now.value = Date.now()), 1000);
if (id && !edit) repeat(load, 15000);
const countdown = computed(() => {
  const v =
    data.value.phase === "RUNNING"
      ? data.value.contestEndTime
      : data.value.contestBeginTime;
  if (!v) return "";
  const s = Math.floor(
    (Date.parse(v.endsWith("Z") ? v : v + "Z") - now.value) / 1000,
  );
  return s > 0
    ? Math.floor(s / 3600) +
        " 时 " +
        (Math.floor(s / 60) % 60) +
        " 分 " +
        (s % 60) +
        " 秒"
    : "";
});
async function save() {
  busy.value = true;
  try {
    const d = await api(
      id ? "contests/" + id : "contests",
      id ? "put" : "post",
      {
        ...f,
        groupId: f.visibility === "PRIVATE" ? f.groupId : null,
        problems: f.problems.map((p: any, i: number) => ({ ...p, seq: i + 1 })),
      },
    );
    router.push("/contests/" + d.id);
  } finally {
    busy.value = false;
  }
}
async function action(a: string) {
  await confirmAction("确认执行该比赛操作？");
  await api(path + "/actions", "post", { action: a });
  location.reload();
}
async function register() {
  await api(path + "/registrations", "post");
  load();
}
async function rate(mode: string) {
  await api("admin/" + path + "/rating", "put", {
    isRated: mode !== "no",
    ratingLimit: mode === "limit" ? 1600 : null,
  });
  load();
}
async function decide(uid: number, state: string) {
  await api(path + "/registrations/" + uid, "put", {
    state,
    reason: admin ? await ask("请输入变更原因") : undefined,
  });
  load();
}
async function invite() {
  await api(path + "/invitations", "post", {
    userIds: (await ask("输入队员用户号，英文逗号分隔")).split(",").map(Number),
  });
  load();
}
async function again() {
  await api(path + "/rejudge", "post", { reason: await ask("整场重测原因") });
  load();
}
function move(i: number) {
  f.problems.splice(i - 1, 0, ...f.problems.splice(i, 1));
}
</script>
<template>
  <el-alert v-if="err" :title="err" type="error" />
  <div v-if="edit" class="box">
    <h1>编排比赛</h1>
    <el-form label-position="top"
      ><el-form-item label="比赛名称"
        ><el-input v-model="f.title" maxlength="20" /></el-form-item
      ><el-form-item label="简介"
        ><el-input type="textarea" v-model="f.description"
      /></el-form-item>
      <div class="line">
        <el-radio-group v-model="f.visibility"
          ><el-radio value="PUBLIC">公开赛</el-radio
          ><el-radio value="PRIVATE">团队私有赛</el-radio></el-radio-group
        ><el-select
          v-if="f.visibility === 'PRIVATE'"
          v-model="f.groupId"
          placeholder="所属团队"
          ><el-option
            v-for="t in teams"
            :key="t.id"
            :label="t.name"
            :value="t.id"
        /></el-select>
      </div>
      <p>按浏览器本地时区填写，保存后统一显示为北京时间。</p>
      <div class="grid">
        <el-form-item v-for="(v, k) in times" :key="k" :label="v"
          ><el-date-picker type="datetime" v-model="f[k]"
        /></el-form-item>
      </div>
      <div class="line">
        封榜分钟数<el-input-number
          v-model="f.frozenTime"
          :min="0"
        /><el-checkbox-group v-model="f.languages"
          ><el-checkbox v-for="(l, i) in langs" :key="i" :value="i">{{
            l
          }}</el-checkbox></el-checkbox-group
        >
      </div>
      <h3>赛题顺序</h3>
      <div class="line">
        <el-input
          v-model="keyword"
          placeholder="搜索题目"
          @keyup.enter="search"
        /><el-button @click="search">查询</el-button
        ><el-select
          placeholder="添加赛题"
          @change="(v: any) => f.problems.push({ problemId: v, title: '' })"
          ><el-option
            v-for="p in entries"
            :key="p.id"
            :value="p.id"
            :label="p.title"
            :disabled="f.problems.some((x: any) => x.problemId === p.id)"
        /></el-select>
      </div>
      <div class="line" v-for="(p, i) in f.problems" :key="p.problemId">
        #{{ p.problemId
        }}<el-input v-model="p.title" placeholder="赛题别名（可选）" /><a
          v-if="i"
          @click="move(Number(i))"
          >上移</a
        ><a @click="f.problems.splice(i, 1)">移除</a>
      </div>
      <br /><el-button type="primary" :loading="busy" @click="save"
        >保存草稿</el-button
      ></el-form
    >
  </div>
  <template v-else-if="!id"
    ><div class="spread">
      <h1>竞赛中心</h1>
      <div class="line">
        <el-input
          v-model="keyword"
          placeholder="搜索比赛"
          @keyup.enter="
            page = 1;
            load();
          "
        /><el-button
          @click="
            page = 1;
            load();
          "
          >查询</el-button
        ><el-button
          v-if="!admin"
          type="primary"
          @click="router.push('/contests/edit')"
          >新建比赛</el-button
        >
      </div>
    </div>
    <div class="box spread" v-for="c in data.items" :key="c.id">
      <div>
        <small
          >{{ c.groupId ? "团队赛" : "公开赛" }} · {{ c.registered }} 人报名 ·
          {{
            c.isRated
              ? c.ratingLimit
                ? "计分 ≤ 1600"
                : "不限分计分"
              : "不计分"
          }}</small
        >
        <h2>
          <router-link :to="'/contests/' + c.id">{{ c.title }}</router-link>
        </h2>
        {{ date(c.contestBeginTime) }} — {{ date(c.contestEndTime) }}
      </div>
      <el-tag>{{ names[c.phase] }}</el-tag>
    </div>
    <el-empty v-if="!data.total" description="暂无比赛" /><el-pagination
      v-model:current-page="page"
      :total="data.total"
      :page-size="20"
      @current-change="load"
  /></template>
  <template v-else
    ><div class="hero">
      <small
        >{{ names[data.phase] }} /
        {{ data.groupId ? "团队赛" : "公开赛" }}</small
      >
      <h1>{{ data.title }}</h1>
      <p class="prose">{{ data.description }}</p>
      <div>
        {{ date(data.contestBeginTime) }} — {{ date(data.contestEndTime) }}
      </div>
      <div v-if="countdown">
        {{ data.phase === "RUNNING" ? "距结束" : "距开赛" }} {{ countdown }}
      </div>
    </div>
    <div class="box">
      <p>
        报名 {{ date(data.registerBeginTime) }} —
        {{ date(data.registerEndTime) }} · {{ data.registered }} 人已报名 ·
        {{ names[data.myState] || "未报名" }}
      </p>
      <p>
        语言 {{ data.languages?.map((i: number) => langs[i]).join(" / ") }}　{{
          data.isRated
            ? data.ratingLimit
              ? "1600 及以下计分"
              : "不限分计分"
            : "不计分"
        }}　{{
          data.ratingLimit && auth.me.rating > 1600
            ? "本场可报名，但不计个人分"
            : ""
        }}
      </p>
      <div class="line">
        <template v-if="data.phase === 'DRAFT' && owner"
          ><router-link :to="'/contests/edit/' + id">编辑</router-link
          ><el-button @click="action('PUBLISH')" type="primary"
            >发布比赛</el-button
          ></template
        >
        <el-button
          v-if="
            data.phase === 'REGISTERING' &&
            !['PENDING', 'APPROVED', 'INVALID'].includes(data.myState)
          "
          type="primary"
          @click="register"
          >{{ data.myState === "INVITED" ? "接受邀请" : "报名参赛" }}</el-button
        >
        <el-button
          v-if="data.captain && data.phase === 'REGISTERING'"
          @click="invite"
          >邀请</el-button
        >
        <el-button
          v-if="data.captain && data.phase === 'ENDED' && !data.makeupOpen"
          @click="action('OPEN_MAKEUP')"
          >开放补题</el-button
        >
        <template v-if="admin"
          ><el-select
            v-if="['REGISTERING', 'UPCOMING', 'WAITING'].includes(data.phase)"
            placeholder="调整计分"
            @change="rate"
            ><el-option label="不计分" value="no" /><el-option
              label="上限 1600"
              value="limit" /><el-option
              label="不限分"
              value="all" /></el-select
          ><el-button v-if="data.phase === 'RUNNING'" @click="action('END')"
            >提前结束</el-button
          ><el-button
            v-if="!data.finalizedAt && data.state === 'PUBLISHED'"
            @click="action('CANCEL')"
            >取消比赛</el-button
          ><el-button @click="again">整场重测</el-button></template
        >
        <el-button
          v-if="(admin || owner) && data.finalizedAt && data.phase === 'ENDED'"
          @click="action('ARCHIVE')"
          >归档</el-button
        >
        <router-link :to="'/submissions?contestId=' + id">我的提交</router-link
        ><router-link
          v-if="['RUNNING', 'ENDED', 'ARCHIVED'].includes(data.phase)"
          :to="'/stats/contests/' + id"
          >比赛统计</router-link
        >
      </div>
    </div>
    <div class="box">
      <el-tabs v-model="tab"
        ><el-tab-pane label="榜单" name="board"
          ><template v-if="board"
            ><div class="spread">
              <p>
                {{
                  board.frozen
                    ? "封榜截至 " + date(board.asOf)
                    : board.provisional
                      ? "暂定成绩"
                      : "最终成绩 · 版本 " + board.finalVersion
                }}
              </p>
              <a
                @click="
                  download(path + '/export', 'board.xlsx', { format: 'xlsx' })
                "
                >导出榜单</a
              >
            </div>
            <el-table :data="board.rows"
              ><el-table-column prop="rank" label="名次" /><el-table-column
                prop="nickname"
                label="选手"
              /><el-table-column prop="solved" label="通过" /><el-table-column
                prop="penalty"
                label="罚时"
              /><el-table-column
                v-for="(c, i) in board.rows[0]?.cells"
                :key="c.seq"
                :label="'#' + c.seq"
                ><template #default="{ row }"
                  ><span :class="row.cells[i].passed ? 'ok' : 'bad'"
                    >{{ row.cells[i].firstBlood ? "★ " : ""
                    }}{{
                      row.cells[i].passed
                        ? "+" + row.cells[i].firstMinute
                        : row.cells[i].attempts
                          ? "-" + row.cells[i].attempts
                          : "—"
                    }}</span
                  ></template
                ></el-table-column
              ></el-table
            ></template
          ><el-empty v-else description="未发布榜单"
        /></el-tab-pane>
        <el-tab-pane label="赛题" name="problems"
          ><p v-for="p in problems" :key="p.seq">
            <router-link
              :to="
                '/problems/' +
                p.problemId +
                (data.phase === 'RUNNING' ? '?kind=CONTEST&cid=' + id : '')
              "
              >{{ p.seq }} · {{ p.title }}</router-link
            >
          </p>
          <p v-if="!problems.length">报名通过后，开赛时开放。</p></el-tab-pane
        >
        <el-tab-pane
          v-if="data.captain || owner || admin"
          label="报名管理"
          name="reg"
          ><div v-for="u in reg" :key="u.userId" class="spread box">
            {{ u.nickname }} · {{ names[u.state] }}
            <div class="line">
              <template v-if="data.captain && u.state === 'PENDING'"
                ><a @click="decide(u.userId, 'APPROVED')">批准</a
                ><a @click="decide(u.userId, 'REJECTED')">拒绝</a></template
              ><a
                v-if="admin && ['INVALID', 'APPROVED'].includes(u.state)"
                @click="
                  decide(
                    u.userId,
                    u.state === 'INVALID' ? 'APPROVED' : 'INVALID',
                  )
                "
                >{{ u.state === "INVALID" ? "恢复成绩" : "判无效" }}</a
              >
            </div>
          </div></el-tab-pane
        ></el-tabs
      >
    </div></template
  >
</template>
