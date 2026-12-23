<script setup lang="ts">
import { ref, nextTick, onUnmounted } from "vue";
import { useRoute } from "vue-router";
import { api, percent, langs, levels } from "./api";
import * as echarts from "echarts";
const route = useRoute(),
  subject = String(route.params.subject),
  titles: Record<string, string> = {
    users: "个人训练",
    teams: "团队训练",
    problems: "题目",
    contests: "竞赛",
  };
const data = ref<any>(),
  ratings = ref<any[]>([]),
  range = ref<Date[]>([]),
  page = ref(1),
  chart = ref(),
  error = ref("");
let graph: echarts.ECharts | undefined;
async function load() {
  try {
    error.value = "";
    data.value = await api(route.path.slice(1), "get", {
      page: page.value,
      from: range.value?.[0]?.toISOString(),
      to: range.value?.[1]?.toISOString(),
    });
    if (subject === "users") ratings.value = (await api("me/ratings")).items;
    await nextTick();
    graph ??= echarts.init(chart.value);
    const t = data.value.members;
    graph.setOption({
      tooltip: { trigger: "axis" },
      legend: {},
      color: ["#1d7864", "#e3aa4d"],
      grid: { left: 45, right: 25, bottom: 35 },
      xAxis: {
        type: "category",
        data: t
          ? t.map((r: any) => r.nickname)
          : data.value.series[0].points.map((r: any) => r.label),
      },
      yAxis: { type: "value", minInterval: 1 },
      series: t
        ? [{ type: "bar", name: "队内积分", data: t.map((r: any) => r.points) }]
        : data.value.series.map((s: any) => ({
            type: "line",
            name: s.key,
            data: s.points.map((p: any) => p.value),
          })),
    });
  } catch (e: any) {
    error.value = e.response?.data?.message || "无法加载统计";
  }
}
load();
function resize() {
  graph?.resize();
}
window.addEventListener("resize", resize);
onUnmounted(() => {
  graph?.dispose();
  window.removeEventListener("resize", resize);
});
</script>
<template>
  <div class="spread">
    <h1>{{ titles[subject] }}统计</h1>
    <div class="line">
      <el-date-picker
        v-model="range"
        type="datetimerange"
        start-placeholder="开始时间"
        end-placeholder="截止时间"
      /><el-button
        @click="
          page = 1;
          load();
        "
        >查询</el-button
      >
    </div>
  </div>
  <el-alert v-if="error" :title="error" type="warning" /><template
    v-else-if="data"
    ><div class="metrics">
      <div
        v-for="(v, k) in {
          有效提交: data.totals.submissions,
          通过次数: data.totals.accepted,
          通过题数: data.totals.solved,
          通过率: percent(data.totals.passRate),
          尝试人数: data.totals.tried,
          通过人数: data.totals.passed,
        }"
        :key="k"
        class="metric"
      >
        {{ k }}<b>{{ v }}</b>
      </div>
    </div>
    <div class="box">
      <h2>{{ data.members ? "成员积分" : "每日提交趋势" }}</h2>
      <div ref="chart" style="height: 295px" />
      <p v-if="data.makeup">
        补题进度 {{ data.makeup.done }} / {{ data.makeup.total }}
      </p>
      <p v-if="data.ranking">
        报名人数 {{ data.ranking.approved }}　平均罚时
        {{ data.ranking.averagePenalty ?? "暂无数据" }}
      </p>
      <div class="line">
        <el-tag v-for="t in data.tags" :key="t.title"
          >{{ t.title }} · {{ t.solved }}</el-tag
        >
      </div>
    </div>
    <div class="box">
      <h2>提交与解题分布</h2>
      <div class="line">
        <el-tag v-for="x in data.languages" :key="x.lang"
          >{{ langs[x.lang] }} · {{ x.amount }} 次 ·
          {{ percent(x.amount / data.totals.submissions) }}</el-tag
        >
        <el-tag type="info" v-for="x in data.difficulty" :key="x.difficulty"
          >{{ levels[x.difficulty] }} · {{ x.solved }} 题</el-tag
        >
      </div>
    </div>
    <div v-if="data.members" class="box">
      <h2>队内日均积分</h2>
      <p>按每日结束时仍在队的学生统计，包含零分成员。默认展示最近 30 天。</p>
      <el-table :data="data.dailyPoints" max-height="265"
        ><el-table-column prop="label" label="日期" /><el-table-column
          prop="members"
          label="人数" /><el-table-column prop="averagePoints" label="人均分"
      /></el-table>
      <h3>团队比赛</h3>
      <el-table :data="data.teamContests"
        ><el-table-column prop="title" label="比赛" /><el-table-column
          prop="averageSolved"
          label="平均通过"
        /><el-table-column
          prop="averagePenalty"
          label="平均罚时"
        /><el-table-column label="补题"
          ><template #default="{ row }"
            >{{ row.doneCount }} / {{ row.requiredCount }}</template
          ></el-table-column
        ></el-table
      >
    </div>
    <div class="box">
      <h2>题目明细</h2>
      <el-table :data="data.items"
        ><el-table-column prop="problemId" label="题号" /><el-table-column
          prop="submissions"
          label="提交" /><el-table-column
          prop="accepted"
          label="通过" /><el-table-column
          prop="tried"
          label="尝试人数" /><el-table-column
          prop="passed"
          label="通过人数" /></el-table
      ><el-pagination
        v-model:current-page="page"
        :total="data.total"
        :page-size="20"
        @current-change="load"
      />
    </div>
    <div class="box" v-if="ratings.length">
      <h2>个人竞赛评分</h2>
      <el-table :data="ratings"
        ><el-table-column prop="title" label="比赛" /><el-table-column
          prop="finalRank"
          label="名次" /><el-table-column
          prop="ratingBefore"
          label="赛前分" /><el-table-column
          prop="ratingDelta"
          label="变化" /><el-table-column prop="ratingReason" label="计分原因"
      /></el-table></div
  ></template>
</template>
