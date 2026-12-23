<script setup lang="ts">
import { ref, reactive } from "vue";
import { useRoute, useRouter } from "vue-router";
import {
  api,
  useAuth,
  roles,
  ask,
  confirmAction,
  upload,
  download,
  date,
} from "./api";
import { ElMessage } from "element-plus";
const auth = useAuth(),
  router = useRouter(),
  path = useRoute().path;
const f = reactive<any>({ role: 0 }),
  busy = ref(false),
  data = ref<any>({}),
  keyword = ref(""),
  page = ref(1),
  log = ref("login"),
  dialog = ref(false);
const profile = reactive({
  nickname: auth.me?.nickname,
  profile: auth.me?.profile,
});
const fields: Record<string, string> = {
  username: "用户名",
  name: "姓名",
  nickname: "昵称",
  school: "学校",
  stuId: "学号",
  teacherId: "工号",
  password: "密码",
};
const states = ["正常", "违规", "禁用"];
async function load() {
  if (path.startsWith("/admin"))
    data.value = await api(
      path.endsWith("users") ? "users" : "logs/" + log.value,
      "get",
      { keyword: keyword.value, page: page.value },
    );
}
load();
async function submit() {
  if (busy.value) return;
  busy.value = true;
  try {
    if (path === "/login") {
      auth.me = await api("auth/login", "post", {
        identifier: f.identifier,
        password: f.password,
      });
      await auth.csrf();
      router.push("/problems");
    } else {
      if (!/^(?=.*[a-zA-Z])(?=.*\d).{8,20}$/.test(f.password || ""))
        return ElMessage.warning("密码为 8～20 位，包含字母和数字");
      const { role, ...body } = f;
      if (path === "/register") {
        await api("auth/register", "post", body);
        router.push("/login");
      } else {
        await api("users", "post", f);
        dialog.value = false;
        await load();
      }
      ElMessage.success("账号已创建");
    }
  } finally {
    busy.value = false;
  }
}
async function save() {
  auth.me = await api("me", "patch", profile);
  ElMessage.success("资料已保存");
}
async function exit(remove = false) {
  if (remove) await confirmAction("确定注销当前账号？");
  await api(
    remove ? "me" : "me/password",
    remove ? "delete" : "put",
    remove ? {} : { oldPassword: f.oldPassword, newPassword: f.newPassword },
  );
  auth.me = null;
  await auth.csrf();
  router.push("/login");
}
async function update(row: any, status: number) {
  await api("users/" + row.id + "/status", "put", {
    status,
    reason: await ask("请输入状态变更原因"),
  });
  load();
}
async function changeRole(row: any) {
  const role = roles.indexOf(await ask("目标角色：学生、教师或管理员"));
  if (role < 0) return ElMessage.warning("角色无效");
  const extra: any = {};
  if (role !== 2) {
    extra.school = await ask("学校");
    extra[role === 0 ? "stuId" : "teacherId"] = await ask(
      role === 0 ? "学号" : "工号",
    );
  }
  await api("users/" + row.id + "/role", "put", {
    role,
    ...extra,
    reason: await ask("填写角色调整原因"),
  });
  load();
}
async function removeUser(row: any) {
  await confirmAction("确定注销用户 " + row.username + "？");
  await api("users/" + row.id, "delete");
  load();
}
async function imported(e: Event) {
  const file = (e.target as HTMLInputElement).files?.[0];
  if (file) data.value = await upload("students/import", file);
}
</script>
<template>
  <div v-if="['/login', '/register'].includes(path) || dialog" class="box auth">
    <small>SIFT / ALGORITHM LAB</small>
    <h1>
      {{
        dialog
          ? "新增用户"
          : path === "/login"
            ? "登录训练空间"
            : "注册学生账号"
      }}
    </h1>
    <el-form label-position="top" @submit.prevent="submit">
      <el-form-item v-if="path === '/login'" label="用户名或学号"
        ><el-input v-model="f.identifier" autocomplete="username"
      /></el-form-item>
      <el-form-item v-if="dialog" label="角色"
        ><el-radio-group v-model="f.role"
          ><el-radio v-for="(x, i) in roles" :key="x" :value="i">{{
            x
          }}</el-radio></el-radio-group
        ></el-form-item
      >
      <template v-for="(label, key) in fields" :key="key">
        <el-form-item
          v-if="
            key === 'password' ||
            (path !== '/login' &&
              (key !== 'teacherId' || f.role === 1) &&
              (key !== 'stuId' || !f.role) &&
              (key !== 'school' || f.role !== 2))
          "
          :label="label"
        >
          <el-input
            v-model="f[key]"
            :type="key === 'password' ? 'password' : 'text'"
            :show-password="key === 'password'"
            :placeholder="
              key === 'password' && path !== '/login'
                ? '8～20 位，包含字母和数字'
                : ''
            " /></el-form-item
      ></template>
      <el-button
        class="full"
        type="primary"
        native-type="submit"
        :loading="busy"
        >{{ path === "/login" ? "登录" : "创建账号" }}</el-button
      >
      <p v-if="dialog"><a @click="dialog = false">返回用户列表</a></p>
      <p v-else>
        <router-link :to="path === '/login' ? '/register' : '/login'">{{
          path === "/login" ? "还没有账号？注册学生账号" : "已有账号？登录"
        }}</router-link>
      </p>
    </el-form>
  </div>
  <template v-else-if="path === '/me'"
    ><h1>个人资料</h1>
    <div class="split">
      <div class="box">
        <h2>{{ auth.me.name }} · {{ auth.me.username }}</h2>
        <p>
          {{ auth.me.school }}　{{ auth.me.stuId || auth.me.teacherId }}　{{
            auth.me.rating
          }}
        </p>
        <el-form label-position="top"
          ><el-form-item label="昵称"
            ><el-input
              v-model="profile.nickname"
              maxlength="10" /></el-form-item
          ><el-form-item label="简介"
            ><el-input
              v-model="profile.profile"
              type="textarea"
              maxlength="100" /></el-form-item
          ><el-button type="primary" @click="save">保存资料</el-button></el-form
        >
      </div>
      <div class="box">
        <h2>账号安全</h2>
        <el-form label-position="top"
          ><el-form-item label="旧密码"
            ><el-input v-model="f.oldPassword" type="password" /></el-form-item
          ><el-form-item label="新密码"
            ><el-input
              v-model="f.newPassword"
              type="password"
              placeholder="8～20 位，包含字母和数字"
          /></el-form-item>
          <div class="line">
            <el-button @click="exit()">修改密码</el-button
            ><el-button type="danger" plain @click="exit(true)"
              >注销账号</el-button
            >
          </div></el-form
        >
      </div>
    </div></template
  >
  <div v-else-if="path === '/students/import'" class="box">
    <h1>导入学生</h1>
    <p>请使用模板，学号按文本填写。每行独立校验。</p>
    <div class="line">
      <el-button @click="download('students/import', 'students.xlsx')"
        >下载模板</el-button
      ><input type="file" accept=".xlsx" @change="imported" />
    </div>
    <h3 v-if="data.errors">成功 {{ data.successCount }} 条</h3>
    <p v-for="x in data.errors" :key="x.row">
      第 {{ x.row }} 行 · {{ x.field }} · {{ x.reason }}
    </p>
  </div>
  <div v-else class="box">
    <template v-if="path === '/admin/users'"
      ><div class="spread">
        <h1>用户管理</h1>
        <div class="line">
          <el-input
            v-model="keyword"
            placeholder="姓名、昵称、用户名"
            @keyup.enter="
              page = 1;
              load();
            "
          /><el-button
            @click="
              page = 1;
              load();
            "
            >搜索</el-button
          ><el-button type="primary" @click="dialog = true">新增用户</el-button>
        </div>
      </div>
      <el-table :data="data.items"
        ><el-table-column prop="id" label="ID" /><el-table-column
          prop="username"
          label="账号"
        /><el-table-column prop="name" label="姓名" /><el-table-column
          prop="school"
          label="学校"
        /><el-table-column label="角色"
          ><template #default="{ row }"
            ><a @click="changeRole(row)">{{ roles[row.role] }}</a></template
          ></el-table-column
        ><el-table-column label="状态" width="135"
          ><template #default="{ row }"
            ><el-select
              :disabled="row.id === auth.me.id"
              :model-value="row.status"
              @change="(v: number) => update(row, v)"
              ><el-option
                v-for="(v, i) in states"
                :key="i"
                :value="i"
                :label="v" /></el-select></template></el-table-column
        ><el-table-column label="操作"
          ><template #default="{ row }"
            ><a v-if="row.id !== auth.me.id" @click="removeUser(row)"
              >注销</a
            ></template
          ></el-table-column
        ></el-table
      ></template
    >
    <template v-else
      ><h1>审计日志</h1>
      <el-radio-group
        v-model="log"
        @change="
          page = 1;
          load();
        "
        ><el-radio-button value="login">登录</el-radio-button
        ><el-radio-button value="audit">操作</el-radio-button></el-radio-group
      ><el-table :data="data.items"
        ><el-table-column
          v-for="k in log === 'login'
            ? ['identifier', 'ip', 'result']
            : ['actorId', 'action', 'target', 'detail']"
          :key="k"
          :prop="k"
          :label="k"
        /><el-table-column label="时间" width="190"
          ><template #default="{ row }">{{
            date(row.createdAt)
          }}</template></el-table-column
        ></el-table
      ></template
    >
    <el-pagination
      v-model:current-page="page"
      :total="data.total"
      :page-size="20"
      @current-change="load"
    />
  </div>
</template>
