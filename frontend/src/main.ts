import { createApp } from "vue";
import { createPinia } from "pinia";
import { createRouter, createWebHashHistory } from "vue-router";
import ElementPlus from "element-plus";
import zhCn from "element-plus/es/locale/lang/zh-cn";
import "element-plus/dist/index.css";
import "./style.css";
import App from "./App.vue";
import { api, useAuth } from "./api";
import Account from "./Account.vue";
import Library from "./Library.vue";
import Competition from "./Competition.vue";
import Community from "./Community.vue";
const Overview = () => import("./Overview.vue");
const routes = [
  ...[
    "/login",
    "/register",
    "/me",
    "/admin/users",
    "/admin/logs",
    "/students/import",
  ].map((path) => ({ path, component: Account })),
  ...[
    "/problems",
    "/problems/edit/:id?",
    "/problems/:id",
    "/makeups",
    "/submissions",
    "/submissions/:id",
  ].map((path) => ({ path, component: Library })),
  ...["/contests", "/contests/edit/:id?", "/contests/:id"].map((path) => ({
    path,
    component: Competition,
  })),
  ...["/teams", "/teams/:id", "/messages", "/admin/monitor"].map((path) => ({
    path,
    component: Community,
  })),
  { path: "/stats/:subject/:id", component: Overview },
  { path: "/:pathMatch(.*)*", redirect: "/problems" },
];
const router = createRouter({ history: createWebHashHistory(), routes });
const app = createApp(App).use(createPinia());
const auth = useAuth();
router.beforeEach((to) => {
  if (to.path.startsWith("/admin") && auth.me?.role !== 2) return "/problems";
  if (
    !auth.me &&
    !["/login", "/register"].includes(to.path) &&
    !/^\/problems(\/\d+)?$/.test(to.path)
  )
    return "/login";
  if (to.path === "/students/import" && !auth.me?.role) return "/problems";
});
async function start() {
  await auth.csrf();
  try {
    auth.me = await api("me", "get", null, true);
  } catch {}
  app.use(router).use(ElementPlus, { locale: zhCn }).mount("#app");
}
start().catch(() => {
  document.body.textContent = "无法连接 SIFT 服务，请确认后端已启动后刷新。";
});
