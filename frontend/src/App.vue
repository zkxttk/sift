<script setup lang="ts">
import { computed, watch, ref, onUnmounted } from "vue";
import { useRouter, useRoute } from "vue-router";
import { api, useAuth, roles, repeat } from "./api";
const auth = useAuth(),
  router = useRouter(),
  route = useRoute();
const menu = computed(() => {
  let m = [["/problems", "题库", "⌘"]];
  if (auth.me) {
    m.push(
      ["/contests", "竞赛", "⚑"],
      ["/submissions", "提交记录", "≡"],
      ["/makeups", "补题", "◷"],
      ["/teams", "团队", "◈"],
      ["/stats/users/" + auth.me.id, "训练统计", "▥"],
      ["/messages", "消息", "✉"],
    );
    if (auth.me.role) m.push(["/students/import", "导入学生", "↥"]);
    if (auth.me.role === 2)
      m.push(
        ["/admin/users", "用户管理", "◎"],
        ["/admin/logs", "审计日志", "≣"],
        ["/admin/monitor", "评测监控", "⌁"],
      );
  }
  return m;
});
async function count() {
  if (auth.me)
    auth.unread = (await api("messages/unread-count", "get", null, true)).count;
}
let stream: EventSource | undefined;
watch(
  () => auth.me?.id,
  (uid) => {
    stream?.close();
    if (uid) {
      count();
      stream = new EventSource("/api/v1/messages/stream");
      stream.onmessage = count;
    }
  },
  { immediate: true },
);
onUnmounted(() => stream?.close());
repeat(count, 15000);
async function logout() {
  await api("auth/logout", "post");
  auth.me = null;
  await auth.csrf();
  router.push("/login");
}
const now = ref(Date.now());
repeat(() => (now.value = Date.now()), 1000);
</script>
<template>
  <aside>
    <router-link class="brand" to="/"><b>∑</b>SIFT</router-link
    ><small>训练空间</small>
    <router-link
      v-for="[path, label, symbol] in menu"
      :key="path"
      :to="path"
      :class="{ active: route.path.startsWith(path) }"
      ><i>{{ symbol }}</i
      >{{ label
      }}<em v-if="path === '/messages' && auth.unread">{{
        auth.unread
      }}</em></router-link
    >
    <footer>ALGORITHM LAB<br />算法训练与竞赛系统</footer>
  </aside>
  <main>
    <header>
      <span
        >工作台　/　<strong>{{
          menu.find((x) => route.path.startsWith(x[0]))?.[1] || "账号"
        }}</strong></span
      >
      <div class="line">
        <small
          >北京时间
          {{
            new Date(now).toLocaleTimeString("zh-CN", {
              timeZone: "Asia/Shanghai",
            })
          }}</small
        >
        <template v-if="auth.me"
          ><router-link to="/me"
            >{{ auth.me.nickname }} · {{ roles[auth.me.role] }}</router-link
          ><el-button text @click="logout">退出</el-button></template
        >
        <template v-else
          ><router-link to="/login">登录</router-link
          ><router-link to="/register">注册</router-link></template
        >
      </div>
    </header>
    <section><router-view :key="route.fullPath" /></section>
  </main>
</template>
