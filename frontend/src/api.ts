import axios from "axios";
import { defineStore } from "pinia";
import { ElMessage, ElMessageBox } from "element-plus";
import { ref, onUnmounted } from "vue";
export const http = axios.create({
  baseURL: "/api/v1/",
  timeout: 30000,
  paramsSerializer: { indexes: null },
});
export const useAuth = defineStore("auth", () => {
  const me = ref<any>(),
    unread = ref(0);
  async function csrf() {
    const c = await api("auth/csrf");
    http.defaults.headers.common[c.headerName] = c.token;
  }
  return { me, unread, csrf };
});
export async function api(
  url: string,
  method = "get",
  body?: any,
  silent = false,
) {
  try {
    return (
      await http.request({
        url,
        method,
        ...(method === "get" ? { params: body } : { data: body }),
      })
    ).data.data;
  } catch (e: any) {
    const d = e.response?.data;
    if (!silent)
      ElMessage.error(
        (d?.message || "网络连接失败") +
          (d?.data?.retryAt ? " · " + date(d.data.retryAt) + " 后再试" : ""),
      );
    if (e.response?.status === 401 && useAuth().me) {
      useAuth().me = null;
      await useAuth().csrf();
      location.hash = "/login";
    }
    throw e;
  }
}
export async function confirmAction(s: string) {
  return ElMessageBox.confirm(s, "确认操作", {
    confirmButtonText: "确定",
    cancelButtonText: "取消",
  });
}
export async function ask(s: string) {
  return (
    await ElMessageBox.prompt(s, "操作确认", {
      inputPattern: /\S/,
      inputErrorMessage: "不能为空",
    })
  ).value;
}
export function date(v: string) {
  return v
    ? new Date(/[Z+]$|[+-]\d\d:\d\d$/.test(v) ? v : v + "Z").toLocaleString(
        "zh-CN",
        { timeZone: "Asia/Shanghai", hour12: false },
      )
    : "—";
}
export const roles = ["学生", "教师", "管理员"],
  levels = ["", "简单", "中等", "困难"],
  langs = ["C++", "Java", "Python 3"],
  verdicts = [
    "通过",
    "答案错误",
    "超时",
    "内存超限",
    "运行错误",
    "编译错误",
    "排队中",
    "评测中",
    "系统错误",
  ],
  modes: Record<string, string> = {
    PRACTICE: "练习",
    CONTEST: "赛中",
    MAKEUP: "补题",
  };
export const percent = (v: any) =>
  v == null ? "暂无数据" : (100 * v).toFixed(2) + "%";
export function repeat(f: () => void, ms: number) {
  const t = setInterval(f, ms);
  onUnmounted(() => clearInterval(t));
  return t;
}
export async function download(url: string, name: string, params?: any) {
  try {
    const r = await http.get(url, { params, responseType: "blob" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(r.data);
    a.download = name;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 5000);
  } catch {
    ElMessage.error("暂时无法导出");
  }
}
export async function upload(url: string, file: File) {
  const form = new FormData();
  form.append("file", file);
  return api(url, "post", form);
}
