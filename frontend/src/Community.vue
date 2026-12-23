<script setup lang="ts">
import { ElMessage } from "element-plus";
import { ref, computed } from "vue";
import { useRoute, useRouter } from "vue-router";
import { api, ask, date, confirmAction, useAuth, repeat } from "./api";
const auth = useAuth(),
  route = useRoute(),
  router = useRouter(),
  path = route.path.slice(1),
  id = route.params.id,
  admin = auth.me.role === 2,
  teacher = auth.me.role === 1;
const page = ref(1),
  data = ref<any>({}),
  rows = ref<any[]>([]),
  apps = ref<any[]>([]),
  list = ref<any[]>([]),
  selected = ref<number[]>([]),
  keyword = ref(""),
  name = ref(""),
  open = ref(false),
  unread = ref(false),
  memberPage = ref(1),
  total = ref(0),
  error = ref("");
const captain = computed(() => auth.me.id === data.value.captainId);
async function load() {
  try {
    error.value = "";
    if (path === "admin/monitor") {
      data.value = await api("monitor/summary");
      rows.value = (await api("monitor/errors")).items;
      return;
    }
    data.value = await api(path, "get", {
      page: page.value,
      unread: unread.value,
      keyword: keyword.value,
    });
    if (id) {
      if (captain.value) apps.value = (await api(path + "/applications")).items;
      if (captain.value || admin || auth.me.groupId === Number(id)) {
        const d = await api(path + "/members", "get", {
          page: memberPage.value,
          size: 100,
        });
        rows.value = d.items;
        total.value = d.total;
      }
    }
    if (path === "messages")
      auth.unread = (await api("messages/unread-count")).count;
  } catch (e: any) {
    error.value = e.response?.data?.message || "加载失败";
  }
}
load();
if (path === "admin/monitor") repeat(load, 10000);
async function run(url: string, m: string, body?: any) {
  await api(url, m, body);
  auth.me = await api("me");
  await load();
}
async function search() {
  list.value = (
    await api("students/search", "get", { keyword: keyword.value, size: 100 })
  ).items;
}
function choose() {
  keyword.value = "";
  selected.value = [];
  open.value = true;
  search();
}
async function create() {
  const r = await api(id ? path + "/members" : "teams", "post", {
    name: name.value,
    studentIds: selected.value,
  });
  open.value = false;
  id ? load() : router.push("/teams/" + r.id);
}
async function leave(uid: number) {
  await confirmAction("移除后本期积分与补题关联将清空，确认继续？");
  await run(path + "/members/" + uid, "delete");
  if (uid === auth.me.id) router.push("/teams");
}
async function manage(op: string) {
  if (op === "delete") {
    await confirmAction("确认解散团队？");
    await api(path, "delete");
    router.push("/teams");
  } else if (op === "rename")
    await run(path, "patch", { name: await ask("新的团队名称") });
  else {
    const opts = (
      await api("teachers", "get", {
        keyword: await ask("输入目标教师姓名或工号"),
      })
    ).items;
    await run(path + "/captain", "put", {
      teacherId: Number(
        await ask(
          "输入教师用户号 · " +
            opts.map((o: any) => o.userId + " " + o.name).join("，"),
        ),
      ),
    });
  }
}
async function pause() {
  await run("monitor/queue", "put", {
    paused: !data.value.paused,
    reason: await ask("填写队列操作原因"),
  });
}
async function announce() {
  await run("announcements", "post", {
    requestId: crypto.randomUUID(),
    content: await ask("公告内容（最多 200 字）"),
  });
}
</script>
<template>
  <el-alert v-if="error" type="warning" :title="error" />
  <template v-if="path === 'admin/monitor'"
    ><div class="spread">
      <h1>评测监控</h1>
      <el-button type="primary" @click="pause">{{
        data.paused ? "恢复队列" : "暂停领取"
      }}</el-button>
    </div>
    <div class="metrics">
      <div
        v-for="(v, k) in {
          节点: data.online ? '在线' : '未连接',
          排队: data.pending,
          运行中: data.running,
          '近 5 分钟': data.recent,
          '平均等待 ms':
            data.averageWaitMs == null ? '—' : Math.round(data.averageWaitMs),
        }"
        :key="k"
        class="metric"
      >
        {{ k }}<b>{{ v }}</b>
      </div>
    </div>
    <div class="box">
      <h2>节点与数据库</h2>
      <p v-for="n in data.nodes" :key="n.nodeName">
        {{ n.nodeName }} · 上次心跳 {{ date(n.heartbeatAt) }}
      </p>
      <p>
        活跃连接 {{ data.connections?.active }}　空闲
        {{ data.connections?.idle }}　等待 {{ data.connections?.waiting }}
      </p>
    </div>
    <div class="box">
      <h2>最近评测异常</h2>
      <el-table :data="rows"
        ><el-table-column label="提交"
          ><template #default="{ row }"
            ><router-link :to="'/submissions/' + row.submitId"
              >#{{ row.submitId }}</router-link
            ></template
          ></el-table-column
        ><el-table-column prop="versionNo" label="版本" /><el-table-column
          prop="attempt"
          label="尝试次数" /><el-table-column prop="diagnostic" label="诊断"
      /></el-table></div
  ></template>
  <div v-else-if="path === 'messages'" class="box">
    <div class="spread">
      <h1>消息中心</h1>
      <div class="line">
        <el-checkbox
          v-model="unread"
          @change="
            page = 1;
            load();
          "
          >只看未读</el-checkbox
        ><el-button @click="run('messages/read-all', 'put')">全部已读</el-button
        ><el-button v-if="admin" type="primary" @click="announce"
          >发布公告</el-button
        >
      </div>
    </div>
    <el-empty v-if="!data.total" description="暂无消息" />
    <div v-for="m in data.items" :key="m.id" class="spread box">
      <div>
        <small>{{ m.kind }} · {{ date(m.receivedAt) }}</small>
        <h3>{{ m.content }}</h3>
      </div>
      <div class="line">
        <a v-if="!m.readAt" @click="run('messages/' + m.id + '/read', 'put')"
          >标记已读</a
        ><a @click="run('messages/' + m.id, 'delete')">删除</a>
      </div>
    </div>
  </div>
  <template v-else-if="!id"
    ><div class="spread">
      <h1>训练团队</h1>
      <div class="line">
        <el-input
          v-model="keyword"
          placeholder="搜索团队"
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
        ><el-button v-if="teacher" type="primary" @click="choose"
          >创建团队</el-button
        >
      </div>
    </div>
    <div class="grid">
      <div v-for="g in data.items" :key="g.id" class="box">
        <small>TEAM / {{ g.id }}</small>
        <h2>
          <router-link :to="'/teams/' + g.id">{{ g.name }}</router-link>
        </h2>
        <p>{{ g.captain }} 老师 · {{ g.memberCount }} / {{ g.capacity }}</p>
        <el-progress
          :percentage="g.memberCount / 4"
          :show-text="false"
          color="#349774"
        /><br /><el-button
          v-if="!auth.me.role && !auth.me.groupId"
          @click="
            run('teams/' + g.id + '/applications', 'post');
            ElMessage.success('申请已提交');
          "
          >申请加入</el-button
        ><router-link v-else :to="'/teams/' + g.id">查看团队 →</router-link>
      </div>
    </div>
    <el-empty v-if="!data.total" description="暂无团队"
  /></template>
  <template v-else
    ><div class="spread">
      <h1>{{ data.name }}</h1>
      <div class="line" v-if="captain">
        <el-button type="primary" @click="choose">添加成员</el-button
        ><a @click="manage('rename')">改名</a
        ><a @click="manage('transfer')">转让</a
        ><a @click="manage('delete')">解散</a>
      </div>
    </div>
    <p>队长 {{ data.captain }} · {{ data.memberCount }} / 400</p>
    <div class="box" v-if="apps.length">
      <h2>待审申请</h2>
      <div class="spread" v-for="a in apps" :key="a.id">
        {{ a.name }} · {{ a.stuId }} · {{ a.school }}
        <div class="line">
          <el-button
            v-for="s in ['APPROVED', 'REJECTED']"
            :key="s"
            @click="run(path + '/applications/' + a.id, 'put', { state: s })"
            >{{ s === "APPROVED" ? "批准" : "拒绝" }}</el-button
          >
        </div>
      </div>
    </div>
    <div class="box" v-if="captain || admin || auth.me.groupId === Number(id)">
      <div class="spread">
        <h2>队内积分</h2>
        <router-link :to="'/stats/teams/' + id">团队统计</router-link>
      </div>
      <el-table :data="rows"
        ><el-table-column prop="rank" label="名次" /><el-table-column
          prop="nickname"
          label="队员"
        /><el-table-column prop="points" label="积分" /><el-table-column
          label="补题"
          ><template #default="{ row }"
            >{{ row.done }} / {{ row.total }}</template
          ></el-table-column
        ><el-table-column label="操作"
          ><template #default="{ row }"
            ><a
              v-if="captain || auth.me.id === row.userId"
              @click="leave(row.userId)"
              >{{ captain ? "移除" : "退出" }}</a
            ></template
          ></el-table-column
        ></el-table
      ><el-pagination
        v-model:current-page="memberPage"
        :total="total"
        :page-size="100"
        @current-change="load"
      /></div
  ></template>
  <el-pagination
    v-if="data.total > 20"
    v-model:current-page="page"
    :total="data.total"
    :page-size="20"
    @current-change="load"
  />
  <el-dialog v-model="open" title="选择学生"
    ><el-input
      v-if="!id"
      v-model="name"
      placeholder="团队名称"
      maxlength="40"
    />
    <p>已选 {{ selected.length }} 人，队长占一个名额。</p>
    <div class="line">
      <el-input
        v-model="keyword"
        placeholder="学号、姓名、学校"
        @keyup.enter="search"
      /><el-button @click="search">搜索</el-button>
    </div>
    <el-scrollbar max-height="320px"
      ><el-checkbox-group v-model="selected"
        ><div v-for="s in list" :key="s.userId">
          <el-checkbox :value="s.userId"
            >{{ s.name }} · {{ s.stuId }} · {{ s.school }}</el-checkbox
          >
        </div></el-checkbox-group
      ></el-scrollbar
    ><el-button type="primary" @click="create">确认</el-button></el-dialog
  >
</template>
