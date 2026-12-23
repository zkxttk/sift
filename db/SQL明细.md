# SIFT 数据库操作明细

[返回业务流程和接口目录](数据库操作与功能对照.md) · [数据库对象定义](数据库操作与功能对照.md#新增数据库对象)

11 个 Mapper 包含 179 条可执行映射（其中 17 条调用存储过程）和 5 个可复用 SQL 片段。文末附[数据库对象原文](#database-sql)。

每节先列出方法、调用方和说明，再附 MyBatis 原文。CALL 的参数由 MyBatis 绑定。点击过程名查看数据库内的 SQL。片段的最后一列为复用它的映射。

[账号与权限](#mapper-account) · [身份校验与公共写入](#mapper-common) · [比赛与报名](#mapper-contest) · [批量导入与导出](#mapper-exchange) · [消息与监控](#mapper-inbox) · [评测调度](#mapper-judge) · [题库与题解](#mapper-problem) · [计分与榜单](#mapper-scoring) · [统计分析](#mapper-stats) · [代码提交与重判](#mapper-submission) · [团队与成员](#mapper-team)

<a id="mapper-account"></a>

## 账号与权限 · AccountMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-account-userview) [userView](../backend/src/main/resources/mapper/AccountMapper.xml#L4) | 片段 | 拼接账号与学生、教师资料 | v_user_detail | [Account.findUser](#sql-account-finduser)、[Account.listUsers](#sql-account-listusers) |
| [SQL](#sql-account-countadmins) [countAdmins](../backend/src/main/resources/mapper/AccountMapper.xml#L9) | 查询 | 检查现有管理员，决定是否初始化 | admin、user | [AccountServiceImpl L40](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L40) |
| [SQL](#sql-account-countproblems) [countProblems](../backend/src/main/resources/mapper/AccountMapper.xml#L13) | 查询 | 检查题库是否为空 | problem | [AccountServiceImpl L42](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L42) |
| [SQL](#sql-account-insertsample) [insertSample](../backend/src/main/resources/mapper/AccountMapper.xml#L17) | 插入 | 写入启动样题 | problem | [AccountServiceImpl L57](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L57) |
| [SQL](#sql-account-lockregistration) [lockRegistration](../backend/src/main/resources/mapper/AccountMapper.xml#L22) | 查询 | 锁住全局单行，串行化注册及身份检查 | queue_control | [AccountServiceImpl L213](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L213) |
| [SQL](#sql-account-insertstudent) [insertStudent](../backend/src/main/resources/mapper/AccountMapper.xml#L26) | 插入 | 新增学生身份 | student | [AccountServiceImpl L250](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L250) |
| [SQL](#sql-account-insertteacher) [insertTeacher](../backend/src/main/resources/mapper/AccountMapper.xml#L30) | 插入 | 新增教师身份 | teacher | [AccountServiceImpl L255](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L255) |
| [SQL](#sql-account-locklogin) [lockLogin](../backend/src/main/resources/mapper/AccountMapper.xml#L34) | 查询 | 按用户名或学号锁定登录账号 | student、user | [AccountServiceImpl L117](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L117) |
| [SQL](#sql-account-finduser) [findUser](../backend/src/main/resources/mapper/AccountMapper.xml#L41) | 查询 | 查询指定账号资料 | v_user_detail | [AccountServiceImpl L153](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L153)、[AccountServiceImpl L182](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L182) |
| [SQL](#sql-account-updateprofile) [updateProfile](../backend/src/main/resources/mapper/AccountMapper.xml#L45) | 更新 | 修改本人昵称和简介 | user | [AccountServiceImpl L159](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L159) |
| [SQL](#sql-account-lockpassword) [lockPassword](../backend/src/main/resources/mapper/AccountMapper.xml#L49) | 查询 | 修改密码前锁定原密码记录 | user | [AccountServiceImpl L168](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L168) |
| [SQL](#sql-account-updatepassword) [updatePassword](../backend/src/main/resources/mapper/AccountMapper.xml#L53) | 更新 | 写入新密码哈希 | user | [AccountServiceImpl L169](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L169) |
| [SQL](#sql-account-listusers) [listUsers](../backend/src/main/resources/mapper/AccountMapper.xml#L57) | 查询 | 按关键词、角色、状态、学校查用户 | v_user_detail | [AccountServiceImpl L176](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L176) |
| [SQL](#sql-account-updatestatus) [updateStatus](../backend/src/main/resources/mapper/AccountMapper.xml#L65) | 更新 | 修改账号状态 | user | [AccountServiceImpl L193](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L193) |
| [SQL](#sql-account-deleteuser) [deleteUser](../backend/src/main/resources/mapper/AccountMapper.xml#L69) | 更新 | 注销账号，写删除时间 | user | [AccountServiceImpl L207](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L207) |
| [SQL](#sql-account-lockrole) [lockRole](../backend/src/main/resources/mapper/AccountMapper.xml#L73) | 查询 | 锁定待操作账号角色 | user | [AccountServiceImpl L214](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L214)、[AccountServiceImpl L225](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L225) |
| [SQL](#sql-account-countotheradmins) [countOtherAdmins](../backend/src/main/resources/mapper/AccountMapper.xml#L77) | 查询 | 检查是否还有可用管理员 | user | [AccountServiceImpl L215](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L215) |
| [SQL](#sql-account-countmemberships) [countMemberships](../backend/src/main/resources/mapper/AccountMapper.xml#L81) | 查询 | 检查是否仍在队 | membership | [AccountServiceImpl L217](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L217) |
| [SQL](#sql-account-countownedteams) [countOwnedTeams](../backend/src/main/resources/mapper/AccountMapper.xml#L85) | 查询 | 检查是否仍任队长 | group | [AccountServiceImpl L217](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L217) |
| [SQL](#sql-account-countopencontests) [countOpenContests](../backend/src/main/resources/mapper/AccountMapper.xml#L89) | 查询 | 检查未完成的赛事关联 | contest、register | [AccountServiceImpl L217](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L217) |
| [SQL](#sql-account-updatedetails) [updateDetails](../backend/src/main/resources/mapper/AccountMapper.xml#L98) | 更新 | 管理员修改姓名、昵称和简介 | user | [AccountServiceImpl L226](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L226) |
| [SQL](#sql-account-updateschool) [updateSchool](../backend/src/main/resources/mapper/AccountMapper.xml#L103) | 更新 | 按身份更新学生或教师学校 | student、teacher | [AccountServiceImpl L233](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L233) |
| [SQL](#sql-account-countapplications) [countApplications](../backend/src/main/resources/mapper/AccountMapper.xml#L109) | 查询 | 检查待处理入队申请 | group_apply | [AccountServiceImpl L245](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L245) |
| [SQL](#sql-account-countusername) [countUsername](../backend/src/main/resources/mapper/AccountMapper.xml#L113) | 查询 | 检查用户名冲突 | user | [AccountServiceImpl L249](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L249) |
| [SQL](#sql-account-countstudent) [countStudent](../backend/src/main/resources/mapper/AccountMapper.xml#L117) | 查询 | 查询是否已有学生身份 | student | [AccountServiceImpl L250](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L250) |
| [SQL](#sql-account-updatestudent) [updateStudent](../backend/src/main/resources/mapper/AccountMapper.xml#L121) | 更新 | 更新学生学号和学校 | student | [AccountServiceImpl L251](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L251) |
| [SQL](#sql-account-countteacher) [countTeacher](../backend/src/main/resources/mapper/AccountMapper.xml#L125) | 查询 | 查询是否已有教师身份 | teacher | [AccountServiceImpl L254](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L254) |
| [SQL](#sql-account-updateteacher) [updateTeacher](../backend/src/main/resources/mapper/AccountMapper.xml#L129) | 更新 | 更新教师工号和学校 | teacher | [AccountServiceImpl L256](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L256) |
| [SQL](#sql-account-ensureadmin) [ensureAdmin](../backend/src/main/resources/mapper/AccountMapper.xml#L133) | 插入 | 确保管理员身份存在 | admin | [AccountServiceImpl L258](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L258) |
| [SQL](#sql-account-updaterole) [updateRole](../backend/src/main/resources/mapper/AccountMapper.xml#L137) | 更新 | 切换账号角色 | user | [AccountServiceImpl L261](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L261) |
| [SQL](#sql-account-listauditlogs) [listAuditLogs](../backend/src/main/resources/mapper/AccountMapper.xml#L141) | 查询 | 按条件查看操作审计 | audit_log | [AccountServiceImpl L272](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L272) |
| [SQL](#sql-account-listloginlogs) [listLoginLogs](../backend/src/main/resources/mapper/AccountMapper.xml#L149) | 查询 | 查看登录记录 | login_log | [AccountServiceImpl L272](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L272) |
| [SQL](#sql-account-createuser) [createUser](../backend/src/main/resources/mapper/AccountMapper.xml#L156) | 过程 | 创建账号及身份记录，冲突返回 0 | [sp_create_user](数据库操作与功能对照.md#sp_create_user) | [AccountServiceImpl L78](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L78) |
| [SQL](#sql-account-recordlogin) [recordLogin](../backend/src/main/resources/mapper/AccountMapper.xml#L160) | 过程 | 记录登录日志并维护失败次数与锁定时间 | [sp_record_login](数据库操作与功能对照.md#sp_record_login) | [AccountServiceImpl L129](../backend/src/main/java/cn/sift/service/impl/AccountServiceImpl.java#L129) |

<a id="sql-account-userview"></a>

### userView · 拼接账号与学生、教师资料

```xml
<sql id="userView">
  select id,username,name,nickname,profile,role,status,school,stuId,teacherId,rating,groupId
  from v_user_detail u where 1=1
</sql>
```

<a id="sql-account-countadmins"></a>

### countAdmins · 检查现有管理员，决定是否初始化

```xml
<select id="countAdmins" resultType="int">
  select count(*) from admin a join user u on a.user_id=u.id where u.role=2 and u.deleted_at is null
</select>
```

<a id="sql-account-countproblems"></a>

### countProblems · 检查题库是否为空

```xml
<select id="countProblems" resultType="int">
  select count(*) from problem
</select>
```

<a id="sql-account-insertsample"></a>

### insertSample · 写入启动样题

```xml
<insert id="insertSample">
  insert into problem(creator,title,desc_path,is_public,difficulty)
    values(#{userId},#{title},#{descriptionKey},1,1)
</insert>
```

<a id="sql-account-lockregistration"></a>

### lockRegistration · 锁住全局单行，串行化注册及身份检查

```xml
<select id="lockRegistration" resultType="map">
  select id from queue_control where id=1 for update
</select>
```

<a id="sql-account-insertstudent"></a>

### insertStudent · 新增学生身份

```xml
<insert id="insertStudent">
  insert into student(user_id,stu_id,school) values(#{userId},#{studentNumber},#{school})
</insert>
```

<a id="sql-account-insertteacher"></a>

### insertTeacher · 新增教师身份

```xml
<insert id="insertTeacher">
  insert into teacher values(#{userId},#{teacherNumber},#{school})
</insert>
```

<a id="sql-account-locklogin"></a>

### lockLogin · 按用户名或学号锁定登录账号

```xml
<select id="lockLogin" resultType="map">
  select u.*,now(3) dbNow from user u left join student s on s.user_id=u.id
    and u.role=0
    where (u.username=#{identifier} or s.stu_id=#{identifier})
    and deleted_at is null for update
</select>
```

<a id="sql-account-finduser"></a>

### findUser · 查询指定账号资料

```xml
<select id="findUser" resultType="map">
  <include refid="userView"/>and u.id=#{userId}
</select>
```

<a id="sql-account-updateprofile"></a>

### updateProfile · 修改本人昵称和简介

```xml
<update id="updateProfile">
  update user set nkname=coalesce(#{nickname},nkname),profile=#{profile} where id=#{userId}
</update>
```

<a id="sql-account-lockpassword"></a>

### lockPassword · 修改密码前锁定原密码记录

```xml
<select id="lockPassword" resultType="string">
  select pwd from user where id=#{userId} for update
</select>
```

<a id="sql-account-updatepassword"></a>

### updatePassword · 写入新密码哈希

```xml
<update id="updatePassword">
  update user set pwd=#{passwordHash} where id=#{userId}
</update>
```

<a id="sql-account-listusers"></a>

### listUsers · 按关键词、角色、状态、学校查用户

```xml
<select id="listUsers" resultType="map">
  <include refid="userView"/>and (#{role} is null or u.role=#{role})
    and (#{status} is null or u.status=#{status})
    and concat(u.name,u.username,u.nickname) like concat('%',#{keyword},'%')
    and u.search_school like concat('%',#{school},'%')
    order by u.id
</select>
```

<a id="sql-account-updatestatus"></a>

### updateStatus · 修改账号状态

```xml
<update id="updateStatus">
  update user set status=#{status} where id=#{userId} and deleted_at is null
</update>
```

<a id="sql-account-deleteuser"></a>

### deleteUser · 注销账号，写删除时间

```xml
<update id="deleteUser">
  update user set deleted_at=now(3) where id=#{userId}
</update>
```

<a id="sql-account-lockrole"></a>

### lockRole · 锁定待操作账号角色

```xml
<select id="lockRole" resultType="map">
  select role from user where id=#{userId} and deleted_at is null for update
</select>
```

<a id="sql-account-countotheradmins"></a>

### countOtherAdmins · 检查是否还有可用管理员

```xml
<select id="countOtherAdmins" resultType="int">
  select count(*) from user where role=2 and status&lt;>2 and deleted_at is null and id&lt;>#{userId}
</select>
```

<a id="sql-account-countmemberships"></a>

### countMemberships · 检查是否仍在队

```xml
<select id="countMemberships" resultType="int">
  select count(*) from membership where active_user=#{userId}
</select>
```

<a id="sql-account-countownedteams"></a>

### countOwnedTeams · 检查是否仍任队长

```xml
<select id="countOwnedTeams" resultType="int">
  select count(*) from `group` where captain_id=#{userId} and deleted_at is null
</select>
```

<a id="sql-account-countopencontests"></a>

### countOpenContests · 检查未完成的赛事关联

```xml
<select id="countOpenContests" resultType="int">
  select count(*) from contest c left join register r on c.id=r.contest_id
    and r.user_id=#{userId}
    where (c.creator=#{userId} or r.user_id is not null)
    and c.deleted_at is null
    and c.state in ('DRAFT','PUBLISHED')
    and c.finalized_at is null
</select>
```

<a id="sql-account-updatedetails"></a>

### updateDetails · 管理员修改姓名、昵称和简介

```xml
<update id="updateDetails">
  update user set name=coalesce(#{name},name),nkname=coalesce(#{nickname},nkname),profile=coalesce(#{profile},profile)
    where id=#{userId}
</update>
```

<a id="sql-account-updateschool"></a>

### updateSchool · 按身份更新学生或教师学校

```xml
<update id="updateSchool">
  update <choose><when test="student">student</when><otherwise>teacher</otherwise></choose>
    set school=#{school}
    where user_id=#{userId}
</update>
```

<a id="sql-account-countapplications"></a>

### countApplications · 检查待处理入队申请

```xml
<select id="countApplications" resultType="int">
  select count(*) from group_apply where user_id=#{userId} and state='PENDING'
</select>
```

<a id="sql-account-countusername"></a>

### countUsername · 检查用户名冲突

```xml
<select id="countUsername" resultType="int">
  select count(*) from user where username=#{username}
</select>
```

<a id="sql-account-countstudent"></a>

### countStudent · 查询是否已有学生身份

```xml
<select id="countStudent" resultType="int">
  select count(*) from student where user_id=#{userId}
</select>
```

<a id="sql-account-updatestudent"></a>

### updateStudent · 更新学生学号和学校

```xml
<update id="updateStudent">
  update student set stu_id=#{studentNumber},school=#{school} where user_id=#{userId}
</update>
```

<a id="sql-account-countteacher"></a>

### countTeacher · 查询是否已有教师身份

```xml
<select id="countTeacher" resultType="int">
  select count(*) from teacher where user_id=#{userId}
</select>
```

<a id="sql-account-updateteacher"></a>

### updateTeacher · 更新教师工号和学校

```xml
<update id="updateTeacher">
  update teacher set teacher_id=#{teacherNumber},school=#{school} where user_id=#{userId}
</update>
```

<a id="sql-account-ensureadmin"></a>

### ensureAdmin · 确保管理员身份存在

```xml
<insert id="ensureAdmin">
  insert into admin values(#{userId}) on duplicate key update user_id=user_id
</insert>
```

<a id="sql-account-updaterole"></a>

### updateRole · 切换账号角色

```xml
<update id="updateRole">
  update user set role=#{role} where id=#{userId}
</update>
```

<a id="sql-account-listauditlogs"></a>

### listAuditLogs · 按条件查看操作审计

```xml
<select id="listAuditLogs" resultType="map">
  select id,actor_id actorId,action,target,detail,created_at createdAt
    from audit_log
    where (#{userId} is null or actor_id=#{userId})
    and action like concat('%',#{action},'%')
    order by id desc
</select>
```

<a id="sql-account-listloginlogs"></a>

### listLoginLogs · 查看登录记录

```xml
<select id="listLoginLogs" resultType="map">
  select id,user_id userId,identifier,ip,result,created_at createdAt
    from login_log
    where (#{userId} is null or user_id=#{userId})
    order by id desc
</select>
```

<a id="sql-account-createuser"></a>

### createUser · 创建账号及身份记录，冲突返回 0

```xml
<select id="createUser" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_create_user(#{username}, #{name}, #{nickname}, #{hash}, #{role}, #{identityNo}, #{school})
</select>
```

<a id="sql-account-recordlogin"></a>

### recordLogin · 记录登录日志并维护失败次数与锁定时间

```xml
<select id="recordLogin" resultType="map" affectData="true" flushCache="true" useCache="false">
  CALL sp_record_login(#{uid}, #{key}, #{ip}, #{result})
</select>
```

<a id="mapper-common"></a>

## 身份校验与公共写入 · CommonMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-common-freezewindow) [freezeWindow](../backend/src/main/resources/mapper/CommonMapper.xml#L4) | 片段 | 判断是否处在封榜时段 | — | [Common.countFrozenContests](#sql-common-countfrozencontests)、[Problem.countFrozenContests](#sql-problem-countfrozencontests)、[Scoring.lockFreezeState](#sql-scoring-lockfreezestate)、[Scoring.frozenBoard](#sql-scoring-frozenboard)、[Scoring.pendingContests](#sql-scoring-pendingcontests) |
| [SQL](#sql-common-lastinsertid) [lastInsertId](../backend/src/main/resources/mapper/CommonMapper.xml#L9) | 查询 | 获取当前连接上次生成的自增 ID | — | [Core L86](../backend/src/main/java/cn/sift/common/Core.java#L86) |
| [SQL](#sql-common-findsessionuser) [findSessionUser](../backend/src/main/resources/mapper/CommonMapper.xml#L13) | 查询 | 从会话账号核对角色、状态及凭据 | user | [Core L129](../backend/src/main/java/cn/sift/common/Core.java#L129) |
| [SQL](#sql-common-insertaudit) [insertAudit](../backend/src/main/resources/mapper/CommonMapper.xml#L17) | 插入 | 记录操作者、动作、对象与说明 | audit_log | [Core L145](../backend/src/main/java/cn/sift/common/Core.java#L145) |
| [SQL](#sql-common-insertmessage) [insertMessage](../backend/src/main/resources/mapper/CommonMapper.xml#L21) | 插入 | 按事件向用户发送通知并去重 | message | [Core L150](../backend/src/main/java/cn/sift/common/Core.java#L150) |
| [SQL](#sql-common-countmembership) [countMembership](../backend/src/main/resources/mapper/CommonMapper.xml#L27) | 查询 | 验证当前团队成员身份 | group、student | [Core L209](../backend/src/main/java/cn/sift/common/Core.java#L209) |
| [SQL](#sql-common-countcaptain) [countCaptain](../backend/src/main/resources/mapper/CommonMapper.xml#L35) | 查询 | 验证当前队长身份 | group | [Core L213](../backend/src/main/java/cn/sift/common/Core.java#L213) |
| [SQL](#sql-common-countfrozencontests) [countFrozenContests](../backend/src/main/resources/mapper/CommonMapper.xml#L39) | 查询 | 判断是否需限制公开统计 | contest | [Core L217](../backend/src/main/java/cn/sift/common/Core.java#L217) |

<a id="sql-common-freezewindow"></a>

### freezeWindow · 判断是否处在封榜时段

```xml
<sql id="freezeWindow">
  c.state='PUBLISHED' and now(3)>=timestampadd(minute,-c.frozen_time,c.contest_end_time)
    and now(3)&lt;c.contest_end_time
</sql>
```

<a id="sql-common-lastinsertid"></a>

### lastInsertId · 获取当前连接上次生成的自增 ID

```xml
<select id="lastInsertId" resultType="int">
  select last_insert_id()
</select>
```

<a id="sql-common-findsessionuser"></a>

### findSessionUser · 从会话账号核对角色、状态及凭据

```xml
<select id="findSessionUser" resultType="map">
  select id,role,status,pwd from user where id=#{userId} and deleted_at is null and status&lt;>2
</select>
```

<a id="sql-common-insertaudit"></a>

### insertAudit · 记录操作者、动作、对象与说明

```xml
<insert id="insertAudit">
  insert into audit_log(actor_id,action,target,detail) values(#{actorId},#{action},#{target},#{detail})
</insert>
```

<a id="sql-common-insertmessage"></a>

### insertMessage · 按事件向用户发送通知并去重

```xml
<insert id="insertMessage">
  insert into message(reciver,kind,event_key,content,target_id)
    values(#{userId},#{kind},#{eventKey},#{content},#{targetId})
    on duplicate key update id=id
</insert>
```

<a id="sql-common-countmembership"></a>

### countMembership · 验证当前团队成员身份

```xml
<select id="countMembership" resultType="int">
  select count(*) from `group` g left join student s on s.group_id=g.id
    and s.user_id=#{userId}
    where g.id=#{groupId}
    and g.deleted_at is null
    and (g.captain_id=#{userId} or s.user_id is not null)
</select>
```

<a id="sql-common-countcaptain"></a>

### countCaptain · 验证当前队长身份

```xml
<select id="countCaptain" resultType="int">
  select count(*) from `group` where id=#{groupId} and captain_id=#{userId} and deleted_at is null
</select>
```

<a id="sql-common-countfrozencontests"></a>

### countFrozenContests · 判断是否需限制公开统计

```xml
<select id="countFrozenContests" resultType="int">
  select count(*) from contest c where <include refid="cn.sift.mapper.CommonMapper.freezeWindow"/>
</select>
```

<a id="mapper-contest"></a>

## 比赛与报名 · ContestMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-contest-contestview) [contestView](../backend/src/main/resources/mapper/ContestMapper.xml#L4) | 片段 | 组合比赛信息、当前阶段和本人报名状态 | register、v_contest_detail | [Contest.findContest](#sql-contest-findcontest)、[Contest.listContests](#sql-contest-listcontests) |
| [SQL](#sql-contest-findcontest) [findContest](../backend/src/main/resources/mapper/ContestMapper.xml#L11) | 查询 | 查询一场比赛，可加锁 | register、v_contest_detail | [ContestServiceImpl L41](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L41) |
| [SQL](#sql-contest-listcontests) [listContests](../backend/src/main/resources/mapper/ContestMapper.xml#L15) | 查询 | 查询未删除比赛及阶段 | register、v_contest_detail | [ContestServiceImpl L49](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L49) |
| [SQL](#sql-contest-finddescription) [findDescription](../backend/src/main/resources/mapper/ContestMapper.xml#L19) | 查询 | 获取比赛描述文件路径 | contest | [ContestServiceImpl L63](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L63) |
| [SQL](#sql-contest-listlanguages) [listLanguages](../backend/src/main/resources/mapper/ContestMapper.xml#L23) | 查询 | 查看允许使用的语言 | contest_lang | [ContestServiceImpl L65](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L65) |
| [SQL](#sql-contest-listentries) [listEntries](../backend/src/main/resources/mapper/ContestMapper.xml#L27) | 查询 | 按题号读取赛题 | contest_problem | [ContestServiceImpl L74](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L74) |
| [SQL](#sql-contest-clearentries) [clearEntries](../backend/src/main/resources/mapper/ContestMapper.xml#L31) | 删除 | 重建赛题前清除旧关联 | contest_problem | [ContestServiceImpl L114](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L114) |
| [SQL](#sql-contest-clearlanguages) [clearLanguages](../backend/src/main/resources/mapper/ContestMapper.xml#L35) | 删除 | 重建语言配置前清除旧配置 | contest_lang | [ContestServiceImpl L115](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L115) |
| [SQL](#sql-contest-insertcontest) [insertContest](../backend/src/main/resources/mapper/ContestMapper.xml#L39) | 插入 | 建立比赛草稿 | contest | [ContestServiceImpl L118](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L118) |
| [SQL](#sql-contest-updatecontest) [updateContest](../backend/src/main/resources/mapper/ContestMapper.xml#L43) | 更新 | 更新比赛配置 | contest | [ContestServiceImpl L132](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L132) |
| [SQL](#sql-contest-insertlanguage) [insertLanguage](../backend/src/main/resources/mapper/ContestMapper.xml#L48) | 插入 | 增加允许语言 | contest_lang | [ContestServiceImpl L147](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L147) |
| [SQL](#sql-contest-findavailableproblem) [findAvailableProblem](../backend/src/main/resources/mapper/ContestMapper.xml#L52) | 查询 | 检查候选赛题 | problem | [ContestServiceImpl L150](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L150) |
| [SQL](#sql-contest-insertentry) [insertEntry](../backend/src/main/resources/mapper/ContestMapper.xml#L58) | 插入 | 添加赛题、题号和赛内标题 | contest_problem | [ContestServiceImpl L152](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L152) |
| [SQL](#sql-contest-deletedraft) [deleteDraft](../backend/src/main/resources/mapper/ContestMapper.xml#L63) | 更新 | 逻辑删除比赛草稿 | contest | [ContestServiceImpl L168](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L168) |
| [SQL](#sql-contest-updaterating) [updateRating](../backend/src/main/resources/mapper/ContestMapper.xml#L67) | 更新 | 启用或取消计分，记录管理员与时间 | contest | [ContestServiceImpl L180](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L180) |
| [SQL](#sql-contest-lockteam) [lockTeam](../backend/src/main/resources/mapper/ContestMapper.xml#L72) | 查询 | 锁定所属团队 | group | [ContestServiceImpl L198](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L198) |
| [SQL](#sql-contest-cancel) [cancel](../backend/src/main/resources/mapper/ContestMapper.xml#L76) | 更新 | 取消比赛并关闭补题 | contest | [ContestServiceImpl L206](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L206) |
| [SQL](#sql-contest-endearly) [endEarly](../backend/src/main/resources/mapper/ContestMapper.xml#L80) | 更新 | 提前结束比赛，修正封榜时长 | contest | [ContestServiceImpl L212](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L212) |
| [SQL](#sql-contest-archive) [archive](../backend/src/main/resources/mapper/ContestMapper.xml#L85) | 更新 | 归档比赛 | contest | [ContestServiceImpl L217](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L217) |
| [SQL](#sql-contest-openmakeup) [openMakeup](../backend/src/main/resources/mapper/ContestMapper.xml#L89) | 更新 | 开放团队补题 | contest | [ContestServiceImpl L222](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L222) |
| [SQL](#sql-contest-lockmembership) [lockMembership](../backend/src/main/resources/mapper/ContestMapper.xml#L93) | 查询 | 锁定报名者的有效入队记录 | membership | [ContestServiceImpl L243](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L243) |
| [SQL](#sql-contest-saveregistration) [saveRegistration](../backend/src/main/resources/mapper/ContestMapper.xml#L97) | 插入 | 写入报名或更新原报名状态 | register | [ContestServiceImpl L245](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L245) |
| [SQL](#sql-contest-listregistrations) [listRegistrations](../backend/src/main/resources/mapper/ContestMapper.xml#L103) | 查询 | 查询报名名单和审核状态 | register、user | [ContestServiceImpl L255](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L255) |
| [SQL](#sql-contest-invite) [invite](../backend/src/main/resources/mapper/ContestMapper.xml#L111) | 插入 | 批量邀请团队在队成员 | membership、register | [ContestServiceImpl L268](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L268) |
| [SQL](#sql-contest-lockregistration) [lockRegistration](../backend/src/main/resources/mapper/ContestMapper.xml#L122) | 查询 | 锁定一条报名记录 | register | [ContestServiceImpl L280](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L280) |
| [SQL](#sql-contest-problemtitle) [problemTitle](../backend/src/main/resources/mapper/ContestMapper.xml#L126) | 查询 | 查看比赛内题名 | contest_problem | [ContestServiceImpl L313](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L313) |
| [SQL](#sql-contest-ratinghistory) [ratingHistory](../backend/src/main/resources/mapper/ContestMapper.xml#L130) | 查询 | 查看个人已结算积分记录 | contest、register | [ContestServiceImpl L327](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L327) |
| [SQL](#sql-contest-publish) [publish](../backend/src/main/resources/mapper/ContestMapper.xml#L139) | 过程 | 核对题目、语言与报名截止时间后发布 | [sp_publish_contest](数据库操作与功能对照.md#sp_publish_contest) | [ContestServiceImpl L201](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L201) |
| [SQL](#sql-contest-reviewregistration) [reviewRegistration](../backend/src/main/resources/mapper/ContestMapper.xml#L143) | 过程 | 审核参赛资格，管理员变更使结算失效 | [sp_review_registration](数据库操作与功能对照.md#sp_review_registration) | [ContestServiceImpl L296](../backend/src/main/java/cn/sift/service/impl/ContestServiceImpl.java#L296) |

<a id="sql-contest-contestview"></a>

### contestView · 组合比赛信息、当前阶段和本人报名状态

```xml
<sql id="contestView">
  select c.*,(select count(*) from register where contest_id=c.id and state='APPROVED') registered,
    r.state myState,r.rating_reason ratingReason
  from v_contest_detail c left join register r on r.contest_id=c.id and r.user_id=#{userId}
  where 1=1
</sql>
```

<a id="sql-contest-findcontest"></a>

### findContest · 查询一场比赛，可加锁

```xml
<select id="findContest" resultType="map">
  <include refid="contestView"/> and c.id=#{contestId}<if test="lock"> FOR UPDATE</if>
</select>
```

<a id="sql-contest-listcontests"></a>

### listContests · 查询未删除比赛及阶段

```xml
<select id="listContests" resultType="map">
  <include refid="contestView"/> order by c.contestBeginTime desc,c.id desc
</select>
```

<a id="sql-contest-finddescription"></a>

### findDescription · 获取比赛描述文件路径

```xml
<select id="findDescription" resultType="map">
  select desc_path from contest where id=#{contestId}
</select>
```

<a id="sql-contest-listlanguages"></a>

### listLanguages · 查看允许使用的语言

```xml
<select id="listLanguages" resultType="integer">
  select lang from contest_lang where contest_id=#{contestId} order by lang
</select>
```

<a id="sql-contest-listentries"></a>

### listEntries · 按题号读取赛题

```xml
<select id="listEntries" resultType="map">
  select id seq,problem_id problemId,title from contest_problem where contest_id=#{contestId} order by id
</select>
```

<a id="sql-contest-clearentries"></a>

### clearEntries · 重建赛题前清除旧关联

```xml
<delete id="clearEntries">
  delete from contest_problem where contest_id=#{contestId}
</delete>
```

<a id="sql-contest-clearlanguages"></a>

### clearLanguages · 重建语言配置前清除旧配置

```xml
<delete id="clearLanguages">
  delete from contest_lang where contest_id=#{contestId}
</delete>
```

<a id="sql-contest-insertcontest"></a>

### insertContest · 建立比赛草稿

```xml
<insert id="insertContest">
  insert into contest set title=#{title},creator=#{creatorId},desc_path=#{descriptionKey},group_id=#{groupId},is_public=#{published},frozen_time=#{frozenTime},register_begin_time=#{registerBegin},register_end_time=#{registerEnd},contest_begin_time=#{contestBegin},contest_end_time=#{contestEnd}
</insert>
```

<a id="sql-contest-updatecontest"></a>

### updateContest · 更新比赛配置

```xml
<update id="updateContest">
  update contest set title=#{title},creator=#{creatorId},desc_path=#{descriptionKey},group_id=#{groupId},is_public=#{published},frozen_time=#{frozenTime},register_begin_time=#{registerBegin},register_end_time=#{registerEnd},contest_begin_time=#{contestBegin},contest_end_time=#{contestEnd}
    where id=#{contestId}
</update>
```

<a id="sql-contest-insertlanguage"></a>

### insertLanguage · 增加允许语言

```xml
<insert id="insertLanguage">
  insert into contest_lang values(#{contestId},#{language})
</insert>
```

<a id="sql-contest-findavailableproblem"></a>

### findAvailableProblem · 检查候选赛题

```xml
<select id="findAvailableProblem" resultType="map">
  select title from problem where id=#{problemId}
    and deleted_at is null
    and (creator=#{creatorId} or is_public=1)
</select>
```

<a id="sql-contest-insertentry"></a>

### insertEntry · 添加赛题、题号和赛内标题

```xml
<insert id="insertEntry">
  insert into contest_problem(contest_id,id,problem_id,title)
    values(#{contestId},#{seq},#{problemId},#{title})
</insert>
```

<a id="sql-contest-deletedraft"></a>

### deleteDraft · 逻辑删除比赛草稿

```xml
<update id="deleteDraft">
  update contest set deleted_at=now(3) where id=#{contestId}
</update>
```

<a id="sql-contest-updaterating"></a>

### updateRating · 启用或取消计分，记录管理员与时间

```xml
<update id="updateRating">
  update contest set is_rated=#{rated},rating_limit=#{ratingLimit},rated_by=#{adminId},rated_at=if(#{rated},now(3),null)
    where id=#{contestId}
</update>
```

<a id="sql-contest-lockteam"></a>

### lockTeam · 锁定所属团队

```xml
<select id="lockTeam" resultType="map">
  select id from `group` where id=#{groupId} for update
</select>
```

<a id="sql-contest-cancel"></a>

### cancel · 取消比赛并关闭补题

```xml
<update id="cancel">
  update contest set state='CANCELLED',makeup_open=0 where id=#{contestId}
</update>
```

<a id="sql-contest-endearly"></a>

### endEarly · 提前结束比赛，修正封榜时长

```xml
<update id="endEarly">
  update contest set frozen_time=least(frozen_time,timestampdiff(minute,contest_begin_time,now(3))),contest_end_time=now(3)
    where id=#{contestId}
</update>
```

<a id="sql-contest-archive"></a>

### archive · 归档比赛

```xml
<update id="archive">
  update contest set state='ARCHIVED' where id=#{contestId}
</update>
```

<a id="sql-contest-openmakeup"></a>

### openMakeup · 开放团队补题

```xml
<update id="openMakeup">
  update contest set makeup_open=1 where id=#{contestId}
</update>
```

<a id="sql-contest-lockmembership"></a>

### lockMembership · 锁定报名者的有效入队记录

```xml
<select id="lockMembership" resultType="map">
  select id from membership where active_user=#{userId} and group_id=#{groupId} for update
</select>
```

<a id="sql-contest-saveregistration"></a>

### saveRegistration · 写入报名或更新原报名状态

```xml
<insert id="saveRegistration">
  insert into register(user_id,contest_id,membership_id,state)
    values(#{userId},#{contestId},#{membershipId},#{state})
    on duplicate key update membership_id=#{membershipId},state=#{state}
</insert>
```

<a id="sql-contest-listregistrations"></a>

### listRegistrations · 查询报名名单和审核状态

```xml
<select id="listRegistrations" resultType="map">
  select r.user_id userId,u.nkname nickname,r.state
    from register r
    join user u on r.user_id=u.id
    where r.contest_id=#{contestId}
    order by r.user_id
</select>
```

<a id="sql-contest-invite"></a>

### invite · 批量邀请团队在队成员

```xml
<insert id="invite">
  insert into register(user_id,contest_id,membership_id,state) select user_id,#{contestId},id,'INVITED'
    from membership
    where active_user=#{userId}
    and group_id=#{groupId}
    and not exists(select 1
    from register
    where user_id=#{userId}
    and contest_id=#{contestId})
</insert>
```

<a id="sql-contest-lockregistration"></a>

### lockRegistration · 锁定一条报名记录

```xml
<select id="lockRegistration" resultType="map">
  select state from register where contest_id=#{contestId} and user_id=#{userId} for update
</select>
```

<a id="sql-contest-problemtitle"></a>

### problemTitle · 查看比赛内题名

```xml
<select id="problemTitle" resultType="map">
  select title from contest_problem where contest_id=#{contestId} and problem_id=#{problemId}
</select>
```

<a id="sql-contest-ratinghistory"></a>

### ratingHistory · 查看个人已结算积分记录

```xml
<select id="ratingHistory" resultType="map">
  select r.contest_id contestId,c.title,r.rating_before ratingBefore,r.rating_deta ratingDelta,r.rating_reason ratingReason,r.final_rank finalRank,c.final_version finalVersion
    from register r
    join contest c on c.id=r.contest_id
    where r.user_id=#{userId}
    and c.finalized_at is not null
    order by c.contest_end_time desc
</select>
```

<a id="sql-contest-publish"></a>

### publish · 核对题目、语言与报名截止时间后发布

```xml
<select id="publish" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_publish_contest(#{cid}, #{actor})
</select>
```

<a id="sql-contest-reviewregistration"></a>

### reviewRegistration · 审核参赛资格，管理员变更使结算失效

```xml
<select id="reviewRegistration" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_review_registration(#{state}, #{reason}, #{cid}, #{uid}, #{admin})
</select>
```

<a id="mapper-exchange"></a>

## 批量导入与导出 · ExchangeMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-exchange-findtag) [findTag](../backend/src/main/resources/mapper/ExchangeMapper.xml#L4) | 查询 | 按名称查找已有标签 | algorithm | [ExchangeServiceImpl L223](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L223) |
| [SQL](#sql-exchange-countduplicateproblems) [countDuplicateProblems](../backend/src/main/resources/mapper/ExchangeMapper.xml#L8) | 查询 | 检查导入题目重名 | problem | [ExchangeServiceImpl L241](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L241) |
| [SQL](#sql-exchange-exportproblem) [exportProblem](../backend/src/main/resources/mapper/ExchangeMapper.xml#L12) | 查询 | 获取导出题目资料 | v_problem_export | [ExchangeServiceImpl L298](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L298) |
| [SQL](#sql-exchange-listtags) [listTags](../backend/src/main/resources/mapper/ExchangeMapper.xml#L19) | 查询 | 读取题目的标签名称 | algorithm、label | [ExchangeServiceImpl L301](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L301) |
| [SQL](#sql-exchange-listcases) [listCases](../backend/src/main/resources/mapper/ExchangeMapper.xml#L25) | 查询 | 按权限导出样例或全部测试点 | test_case | [ExchangeServiceImpl L315](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L315) |
| [SQL](#sql-exchange-exportrating) [exportRating](../backend/src/main/resources/mapper/ExchangeMapper.xml#L29) | 查询 | 导出参赛学生学号及积分变化 | register、student | [ExchangeServiceImpl L346](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L346) |
| [SQL](#sql-exchange-finishimport) [finishImport](../backend/src/main/resources/mapper/ExchangeMapper.xml#L36) | 过程 | 检查导入题目的隐藏点并设置可见性 | [sp_import_problem](数据库操作与功能对照.md#sp_import_problem) | [ExchangeServiceImpl L244](../backend/src/main/java/cn/sift/service/impl/ExchangeServiceImpl.java#L244) |

<a id="sql-exchange-findtag"></a>

### findTag · 按名称查找已有标签

```xml
<select id="findTag" resultType="map">
  select id from algorithm where title=#{title}
</select>
```

<a id="sql-exchange-countduplicateproblems"></a>

### countDuplicateProblems · 检查导入题目重名

```xml
<select id="countDuplicateProblems" resultType="int">
  select count(*) from problem where creator=#{creatorId} and title=#{title} and deleted_at is null
</select>
```

<a id="sql-exchange-exportproblem"></a>

### exportProblem · 获取导出题目资料

```xml
<select id="exportProblem" resultType="map">
  select title,desc_path,difficulty,time_ms,memory_mb,is_public
    from v_problem_export
    where id=#{problemId}
    and (is_public=1 or creator=#{userId})
</select>
```

<a id="sql-exchange-listtags"></a>

### listTags · 读取题目的标签名称

```xml
<select id="listTags" resultType="string">
  select a.title from label l join algorithm a on a.id=l.algorithm_id
    where l.problem_id=#{problemId}
    order by a.id
</select>
```

<a id="sql-exchange-listcases"></a>

### listCases · 按权限导出样例或全部测试点

```xml
<select id="listCases" resultType="map">
  select * from test_case where problem_id=#{problemId} and (is_sample=1 or #{includeCases}=1) order by seq
</select>
```

<a id="sql-exchange-exportrating"></a>

### exportRating · 导出参赛学生学号及积分变化

```xml
<select id="exportRating" resultType="map">
  select s.stu_id,r.rating_deta from register r
    left join student s on r.user_id=s.user_id
    where r.user_id=#{userId}
    and r.contest_id=#{contestId}
</select>
```

<a id="sql-exchange-finishimport"></a>

### finishImport · 检查导入题目的隐藏点并设置可见性

```xml
<update id="finishImport">
  CALL sp_import_problem(#{pid}, #{creator}, #{published})
</update>
```

<a id="mapper-inbox"></a>

## 消息与监控 · InboxMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-inbox-messageview) [messageView](../backend/src/main/resources/mapper/InboxMapper.xml#L4) | 片段 | 公共消息字段 | message | [Inbox.listMessages](#sql-inbox-listmessages)、[Inbox.findMessage](#sql-inbox-findmessage) |
| [SQL](#sql-inbox-listmessages) [listMessages](../backend/src/main/resources/mapper/InboxMapper.xml#L11) | 查询 | 筛选用户消息 | message | [InboxServiceImpl L30](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L30) |
| [SQL](#sql-inbox-findmessage) [findMessage](../backend/src/main/resources/mapper/InboxMapper.xml#L17) | 查询 | 读取消息详情 | message | [InboxServiceImpl L35](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L35) |
| [SQL](#sql-inbox-countunread) [countUnread](../backend/src/main/resources/mapper/InboxMapper.xml#L21) | 查询 | 统计未读数 | message | [InboxServiceImpl L40](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L40) |
| [SQL](#sql-inbox-markallread) [markAllRead](../backend/src/main/resources/mapper/InboxMapper.xml#L25) | 更新 | 全部标为已读 | message | [InboxServiceImpl L45](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L45) |
| [SQL](#sql-inbox-markread) [markRead](../backend/src/main/resources/mapper/InboxMapper.xml#L29) | 更新 | 标记单条已读 | message | [InboxServiceImpl L51](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L51) |
| [SQL](#sql-inbox-deletemessage) [deleteMessage](../backend/src/main/resources/mapper/InboxMapper.xml#L36) | 更新 | 逻辑删除消息 | message | [InboxServiceImpl L57](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L57) |
| [SQL](#sql-inbox-insertreminders) [insertReminders](../backend/src/main/resources/mapper/InboxMapper.xml#L40) | 插入 | 给已通过报名的用户发送赛前半小时提醒 | contest、message、register | [InboxServiceImpl L73](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L73) |
| [SQL](#sql-inbox-latestmessageid) [latestMessageId](../backend/src/main/resources/mapper/InboxMapper.xml#L51) | 查询 | 获取最新消息 ID 用于推送 | message | [InboxServiceImpl L98](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L98) |
| [SQL](#sql-inbox-queuesummary) [queueSummary](../backend/src/main/resources/mapper/InboxMapper.xml#L55) | 查询 | 汇总排队数、运行数和平均等待时间 | judge_job | [InboxServiceImpl L113](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L113) |
| [SQL](#sql-inbox-countrecentsubmissions) [countRecentSubmissions](../backend/src/main/resources/mapper/InboxMapper.xml#L60) | 查询 | 统计最近 5 分钟提交量 | submit | [InboxServiceImpl L114](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L114) |
| [SQL](#sql-inbox-listnodes) [listNodes](../backend/src/main/resources/mapper/InboxMapper.xml#L64) | 查询 | 查看评测节点和心跳 | v_judge_monitor | [InboxServiceImpl L116](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L116) |
| [SQL](#sql-inbox-queuepaused) [queuePaused](../backend/src/main/resources/mapper/InboxMapper.xml#L68) | 查询 | 读取队列暂停开关 | queue_control | [InboxServiceImpl L117](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L117) |
| [SQL](#sql-inbox-recentfailures) [recentFailures](../backend/src/main/resources/mapper/InboxMapper.xml#L72) | 查询 | 查询最近 100 条系统错误任务 | judge_job | [InboxServiceImpl L134](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L134) |
| [SQL](#sql-inbox-updatequeue) [updateQueue](../backend/src/main/resources/mapper/InboxMapper.xml#L79) | 更新 | 暂停或恢复任务领取 | queue_control | [InboxServiceImpl L141](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L141) |
| [SQL](#sql-inbox-sendannouncement) [sendAnnouncement](../backend/src/main/resources/mapper/InboxMapper.xml#L83) | 过程 | 按请求键发布公告并返回接收人数 | [sp_send_announcement](数据库操作与功能对照.md#sp_send_announcement) | [InboxServiceImpl L67](../backend/src/main/java/cn/sift/service/impl/InboxServiceImpl.java#L67) |

<a id="sql-inbox-messageview"></a>

### messageView · 公共消息字段

```xml
<sql id="messageView">
  select id,kind,content,target_id targetId,recive_time receivedAt,read_at readAt
    from message
    where reciver=#{userId}
    and deleted_at is null
</sql>
```

<a id="sql-inbox-listmessages"></a>

### listMessages · 筛选用户消息

```xml
<select id="listMessages" resultType="map">
  <include refid="messageView"/>and (#{kind} is null or kind=#{kind})
    and (#{unread}=0 or read_at is null)
    order by id desc
</select>
```

<a id="sql-inbox-findmessage"></a>

### findMessage · 读取消息详情

```xml
<select id="findMessage" resultType="map">
  <include refid="messageView"/>and id=#{messageId}
</select>
```

<a id="sql-inbox-countunread"></a>

### countUnread · 统计未读数

```xml
<select id="countUnread" resultType="int">
  select count(*) from message where reciver=#{userId} and deleted_at is null and read_at is null
</select>
```

<a id="sql-inbox-markallread"></a>

### markAllRead · 全部标为已读

```xml
<update id="markAllRead">
  update message set read_at=now(3) where reciver=#{userId} and read_at is null and deleted_at is null
</update>
```

<a id="sql-inbox-markread"></a>

### markRead · 标记单条已读

```xml
<update id="markRead">
  update message set read_at=coalesce(read_at,now(3))
    where reciver=#{userId}
    and id=#{messageId}
    and deleted_at is null
</update>
```

<a id="sql-inbox-deletemessage"></a>

### deleteMessage · 逻辑删除消息

```xml
<update id="deleteMessage">
  update message set deleted_at=now(3) where reciver=#{userId} and id=#{messageId} and deleted_at is null
</update>
```

<a id="sql-inbox-insertreminders"></a>

### insertReminders · 给已通过报名的用户发送赛前半小时提醒

```xml
<insert id="insertReminders">
  insert into message(reciver,kind,event_key,content,target_id) select r.user_id,'REMINDER',concat(c.id,'-',c.contest_begin_time),concat('即将开赛 · ',c.title),c.id
    from contest c
    join register r on r.contest_id=c.id
    where r.state='APPROVED'
    and c.state='PUBLISHED'
    and now(3)>=c.contest_begin_time-interval 30 minute
    and now(3)&lt;c.contest_begin_time
    on duplicate key update content=message.content
</insert>
```

<a id="sql-inbox-latestmessageid"></a>

### latestMessageId · 获取最新消息 ID 用于推送

```xml
<select id="latestMessageId" resultType="int">
  select coalesce(max(id),0) from message where reciver=#{userId}
</select>
```

<a id="sql-inbox-queuesummary"></a>

### queueSummary · 汇总排队数、运行数和平均等待时间

```xml
<select id="queueSummary" resultType="map">
  select count(if(status=6,1,null)) pending,count(if(status=7,1,null)) running,avg(timestampdiff(microsecond,queued_at,started_at)/1000) averageWaitMs
    from judge_job
</select>
```

<a id="sql-inbox-countrecentsubmissions"></a>

### countRecentSubmissions · 统计最近 5 分钟提交量

```xml
<select id="countRecentSubmissions" resultType="int">
  select count(*) from submit where submit_time>now(3)-interval 5 minute
</select>
```

<a id="sql-inbox-listnodes"></a>

### listNodes · 查看评测节点和心跳

```xml
<select id="listNodes" resultType="map">
  select node_name nodeName,heartbeat_at heartbeatAt from v_judge_monitor
</select>
```

<a id="sql-inbox-queuepaused"></a>

### queuePaused · 读取队列暂停开关

```xml
<select id="queuePaused" resultType="int">
  select paused+0 from queue_control where id=1
</select>
```

<a id="sql-inbox-recentfailures"></a>

### recentFailures · 查询最近 100 条系统错误任务

```xml
<select id="recentFailures" resultType="map">
  select submit_id submitId,version_no versionNo,attempt,diagnostic,finished_at finishedAt
    from judge_job
    where status=8
    order by finished_at desc limit 100
</select>
```

<a id="sql-inbox-updatequeue"></a>

### updateQueue · 暂停或恢复任务领取

```xml
<update id="updateQueue">
  update queue_control set paused=#{paused} where id=1
</update>
```

<a id="sql-inbox-sendannouncement"></a>

### sendAnnouncement · 按请求键发布公告并返回接收人数

```xml
<select id="sendAnnouncement" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_send_announcement(#{sender}, #{content}, #{event})
</select>
```

<a id="mapper-judge"></a>

## 评测调度 · JudgeMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-judge-updateheartbeat) [updateHeartbeat](../backend/src/main/resources/mapper/JudgeMapper.xml#L4) | 插入 | 登记 Judge0 并在在线时刷新心跳 | judge_node | [JudgeWorker L53](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L53) |
| [SQL](#sql-judge-insertofflinealert) [insertOfflineAlert](../backend/src/main/resources/mapper/JudgeMapper.xml#L10) | 插入 | 向管理员发送评测离线告警 | judge_node、message、user | [JudgeWorker L54](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L54) |
| [SQL](#sql-judge-renewlease) [renewLease](../backend/src/main/resources/mapper/JudgeMapper.xml#L21) | 更新 | 按版本、节点及尝试次数续租 | judge_job | [JudgeWorker L59](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L59) |
| [SQL](#sql-judge-recoverexpiredjobs) [recoverExpiredJobs](../backend/src/main/resources/mapper/JudgeMapper.xml#L31) | 更新 | 回收过期任务并同步提交状态 | judge_job、submit | [JudgeWorker L60](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L60) |
| [SQL](#sql-judge-listcases) [listCases](../backend/src/main/resources/mapper/JudgeMapper.xml#L39) | 查询 | 按序读取测试点和文件路径 | test_case | [JudgeWorker L110](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L110) |
| [SQL](#sql-judge-claimjob) [claimJob](../backend/src/main/resources/mapper/JudgeMapper.xml#L43) | 过程 | 领取并锁定一个排队任务，分配节点和租约 | [sp_claim_judge_job](数据库操作与功能对照.md#sp_claim_judge_job) | [JudgeWorker L89](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L89) |
| [SQL](#sql-judge-finishjob) [finishJob](../backend/src/main/resources/mapper/JudgeMapper.xml#L47) | 过程 | 校验租约、批量写入逐点结果、处理重试和最终状态 | [sp_finish_judge_job](数据库操作与功能对照.md#sp_finish_judge_job) | [JudgeWorker L149](../backend/src/main/java/cn/sift/service/impl/JudgeWorker.java#L149) |

<a id="sql-judge-updateheartbeat"></a>

### updateHeartbeat · 登记 Judge0 并在在线时刷新心跳

```xml
<insert id="updateHeartbeat">
  insert into judge_node(node_name,heartbeat_at)
    values('Judge0',if(#{online},now(3),null))
    on duplicate key update heartbeat_at=if(#{online},now(3),heartbeat_at)
</insert>
```

<a id="sql-judge-insertofflinealert"></a>

### insertOfflineAlert · 向管理员发送评测离线告警

```xml
<insert id="insertOfflineAlert">
  insert into message(reciver,kind,event_key,content) select u.id,'OFFLINE',concat('Judge0-',coalesce(heartbeat_at,'never')),'隔离评测服务未连接，队列已保留'
    from user u cross
    join judge_node j
    where u.role=2
    and u.deleted_at is null
    and j.node_name='Judge0'
    and (heartbeat_at is null or heartbeat_at&lt;now(3)-interval 30 second)
    on duplicate key update content=message.content
</insert>
```

<a id="sql-judge-renewlease"></a>

### renewLease · 按版本、节点及尝试次数续租

```xml
<update id="renewLease">
  update judge_job set lease_until=now(3)+interval 60 second
    where submit_id=#{submissionId}
    and version_no=#{version}
    and attempt=#{attempt}
    and node_id=#{nodeId}
    and status=7
    and lease_until>now(3)
</update>
```

<a id="sql-judge-recoverexpiredjobs"></a>

### recoverExpiredJobs · 回收过期任务并同步提交状态

```xml
<update id="recoverExpiredJobs">
  update judge_job j join submit s on s.id=j.submit_id
    and s.version_no=j.version_no
    set s.status=if(j.attempt>=3,8,6),j.status=if(j.attempt>=3,8,6),j.lease_until=null,j.finished_at=if(j.attempt>=3,now(3),null),j.diagnostic='节点租约已过期'
    where j.status=7
    and j.lease_until&lt;=now(3)
</update>
```

<a id="sql-judge-listcases"></a>

### listCases · 按序读取测试点和文件路径

```xml
<select id="listCases" resultType="map">
  select id,input_path,output_path from test_case where problem_id=#{problemId} order by seq
</select>
```

<a id="sql-judge-claimjob"></a>

### claimJob · 领取并锁定一个排队任务，分配节点和租约

```xml
<select id="claimJob" resultType="map" affectData="true" flushCache="true" useCache="false">
  CALL sp_claim_judge_job(#{nodeName})
</select>
```

<a id="sql-judge-finishjob"></a>

### finishJob · 校验租约、批量写入逐点结果、处理重试和最终状态

```xml
<update id="finishJob">
  CALL sp_finish_judge_job(#{sid}, #{version}, #{attempt}, #{node}, #{verdict}, #{cases})
</update>
```

<a id="mapper-problem"></a>

## 题库与题解 · ProblemMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-problem-countfrozencontests) [countFrozenContests](../backend/src/main/resources/mapper/ProblemMapper.xml#L4) | 查询 | 检查是否有比赛封榜 | contest | [ProblemServiceImpl L23](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L23) |
| [SQL](#sql-problem-authorizedcontest) [authorizedContest](../backend/src/main/resources/mapper/ProblemMapper.xml#L8) | 查询 | 检查比赛访问授权 | contest、group、register | [ProblemServiceImpl L55](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L55) |
| [SQL](#sql-problem-finddescription) [findDescription](../backend/src/main/resources/mapper/ProblemMapper.xml#L19) | 查询 | 读取题面文件路径 | problem | [ProblemServiceImpl L75](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L75) |
| [SQL](#sql-problem-listaccesscontests) [listAccessContests](../backend/src/main/resources/mapper/ProblemMapper.xml#L23) | 查询 | 查找有权访问该题的比赛 | contest、contest_problem、group、membership、register | [ProblemServiceImpl L81](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L81) |
| [SQL](#sql-problem-countmakeups) [countMakeups](../backend/src/main/resources/mapper/ProblemMapper.xml#L42) | 查询 | 检查补题权限 | v_makeup | [ProblemServiceImpl L87](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L87) |
| [SQL](#sql-problem-counthiddencases) [countHiddenCases](../backend/src/main/resources/mapper/ProblemMapper.xml#L46) | 查询 | 统计隐藏测试点 | test_case | [ProblemServiceImpl L95](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L95) |
| [SQL](#sql-problem-lockproblem) [lockProblem](../backend/src/main/resources/mapper/ProblemMapper.xml#L50) | 查询 | 锁定题目供修改检查 | problem | [ProblemServiceImpl L99](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L99) |
| [SQL](#sql-problem-countsubmissions) [countSubmissions](../backend/src/main/resources/mapper/ProblemMapper.xml#L54) | 查询 | 判断题目是否已有提交 | submit | [ProblemServiceImpl L101](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L101) |
| [SQL](#sql-problem-countpublishedentries) [countPublishedEntries](../backend/src/main/resources/mapper/ProblemMapper.xml#L58) | 查询 | 判断题目是否被非草稿比赛引用 | contest、contest_problem | [ProblemServiceImpl L101](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L101) |
| [SQL](#sql-problem-deleteproblem) [deleteProblem](../backend/src/main/resources/mapper/ProblemMapper.xml#L65) | 更新 | 逻辑删除题目 | problem | [ProblemServiceImpl L181](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L181) |
| [SQL](#sql-problem-hiddencases) [hiddenCases](../backend/src/main/resources/mapper/ProblemMapper.xml#L69) | 查询 | 读取隐藏测试点，序号还原 | test_case | [ProblemServiceImpl L192](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L192) |
| [SQL](#sql-problem-listtags) [listTags](../backend/src/main/resources/mapper/ProblemMapper.xml#L77) | 查询 | 查询算法标签 | algorithm | [ProblemServiceImpl L217](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L217) |
| [SQL](#sql-problem-inserttag) [insertTag](../backend/src/main/resources/mapper/ProblemMapper.xml#L81) | 插入 | 创建标签 | algorithm | [ProblemServiceImpl L224](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L224) |
| [SQL](#sql-problem-updatetag) [updateTag](../backend/src/main/resources/mapper/ProblemMapper.xml#L85) | 更新 | 重命名标签 | algorithm | [ProblemServiceImpl L231](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L231) |
| [SQL](#sql-problem-deletetag) [deleteTag](../backend/src/main/resources/mapper/ProblemMapper.xml#L89) | 删除 | 物理删除标签 | algorithm | [ProblemServiceImpl L238](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L238) |
| [SQL](#sql-problem-listtutorials) [listTutorials](../backend/src/main/resources/mapper/ProblemMapper.xml#L93) | 查询 | 查询题解列表 | tutorial | [ProblemServiceImpl L245](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L245) |
| [SQL](#sql-problem-inserttutorial) [insertTutorial](../backend/src/main/resources/mapper/ProblemMapper.xml#L101) | 插入 | 发布题解，保存正文路径 | tutorial | [ProblemServiceImpl L254](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L254) |
| [SQL](#sql-problem-tutorialproblem) [tutorialProblem](../backend/src/main/resources/mapper/ProblemMapper.xml#L106) | 查询 | 查询题解归属和作者 | tutorial | [ProblemServiceImpl L261](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L261) |
| [SQL](#sql-problem-updatetutorial) [updateTutorial](../backend/src/main/resources/mapper/ProblemMapper.xml#L110) | 更新 | 更新题解正文路径 | tutorial | [ProblemServiceImpl L262](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L262) |
| [SQL](#sql-problem-deletetutorial) [deleteTutorial](../backend/src/main/resources/mapper/ProblemMapper.xml#L117) | 更新 | 逻辑删除题解 | tutorial | [ProblemServiceImpl L269](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L269) |
| [SQL](#sql-problem-listmakeups) [listMakeups](../backend/src/main/resources/mapper/ProblemMapper.xml#L121) | 查询 | 按条件筛选个人补题任务 | problem、v_makeup | [ProblemServiceImpl L275](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L275) |
| [SQL](#sql-problem-tagids) [tagIds](../backend/src/main/resources/mapper/ProblemMapper.xml#L131) | 查询 | 查找题目关联的标签 ID | label | [ProblemServiceImpl L277](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L277) |
| [SQL](#sql-problem-problems) [problems](../backend/src/main/resources/mapper/ProblemMapper.xml#L135) | 查询 | 查询题库或单题，计算权限和通过状态 | contest、contest_problem、group、label、membership、register、v_effective_submission、v_problem_detail | [ProblemServiceImpl L38](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L38)、[ProblemServiceImpl L62](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L62) |
| [SQL](#sql-problem-saveproblem) [saveProblem](../backend/src/main/resources/mapper/ProblemMapper.xml#L158) | 过程 | 保存题目及标签 | [sp_save_problem](数据库操作与功能对照.md#sp_save_problem) | [ProblemServiceImpl L164](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L164) |
| [SQL](#sql-problem-replacecases) [replaceCases](../backend/src/main/resources/mapper/ProblemMapper.xml#L162) | 过程 | 批量替换样例或隐藏测试点 | [sp_replace_cases](数据库操作与功能对照.md#sp_replace_cases) | [ProblemServiceImpl L127](../backend/src/main/java/cn/sift/service/impl/ProblemServiceImpl.java#L127) |

<a id="sql-problem-countfrozencontests"></a>

### countFrozenContests · 检查是否有比赛封榜

```xml
<select id="countFrozenContests" resultType="int">
  select count(*) from contest c where <include refid="cn.sift.mapper.CommonMapper.freezeWindow"/>
</select>
```

<a id="sql-problem-authorizedcontest"></a>

### authorizedContest · 检查比赛访问授权

```xml
<select id="authorizedContest" resultType="map">
  select c.group_id,g.captain_id from contest c
    join register r on r.contest_id=c.id
    left join `group` g on g.id=c.group_id
    where c.id=#{contestId}
    and r.user_id=#{userId}
    and r.state='APPROVED'
    and c.state in ('PUBLISHED','ARCHIVED')
    and now(3)>=c.contest_begin_time
</select>
```

<a id="sql-problem-finddescription"></a>

### findDescription · 读取题面文件路径

```xml
<select id="findDescription" resultType="map">
  select desc_path from problem where id=#{problemId}
</select>
```

<a id="sql-problem-listaccesscontests"></a>

### listAccessContests · 查找有权访问该题的比赛

```xml
<select id="listAccessContests" resultType="map">
  select c.id,now(3)&lt;c.contest_end_time running
    from contest c
    join contest_problem cp on cp.contest_id=c.id
    join register r on r.contest_id=c.id
    where cp.problem_id=#{problemId}
    and r.user_id=#{userId}
    and r.state='APPROVED'
    and c.state in ('PUBLISHED','ARCHIVED')
    and now(3)>=c.contest_begin_time
    and (c.is_public=1 or exists(select 1
    from membership m
    where m.id=r.membership_id
    and m.active_user=r.user_id) or exists(select 1
    from `group` g
    where g.id=c.group_id
    and g.captain_id=r.user_id))
</select>
```

<a id="sql-problem-countmakeups"></a>

### countMakeups · 检查补题权限

```xml
<select id="countMakeups" resultType="int">
  select count(*) from v_makeup where user_id=#{userId} and problem_id=#{problemId}
</select>
```

<a id="sql-problem-counthiddencases"></a>

### countHiddenCases · 统计隐藏测试点

```xml
<select id="countHiddenCases" resultType="int">
  select count(*) from test_case where problem_id=#{problemId} and is_sample=0
</select>
```

<a id="sql-problem-lockproblem"></a>

### lockProblem · 锁定题目供修改检查

```xml
<select id="lockProblem" resultType="map">
  select creator from problem where id=#{problemId} and deleted_at is null for update
</select>
```

<a id="sql-problem-countsubmissions"></a>

### countSubmissions · 判断题目是否已有提交

```xml
<select id="countSubmissions" resultType="int">
  select count(*) from submit where problem_id=#{problemId}
</select>
```

<a id="sql-problem-countpublishedentries"></a>

### countPublishedEntries · 判断题目是否被非草稿比赛引用

```xml
<select id="countPublishedEntries" resultType="int">
  select count(*) from contest_problem cp
    join contest c on cp.contest_id=c.id
    where cp.problem_id=#{problemId}
    and c.state&lt;>'DRAFT'
</select>
```

<a id="sql-problem-deleteproblem"></a>

### deleteProblem · 逻辑删除题目

```xml
<update id="deleteProblem">
  update problem set deleted_at=now(3) where id=#{problemId} and (creator=#{userId} or #{role}=2)
</update>
```

<a id="sql-problem-hiddencases"></a>

### hiddenCases · 读取隐藏测试点，序号还原

```xml
<select id="hiddenCases" resultType="map">
  select seq-10000 seq,input_path,output_path
    from test_case
    where problem_id=#{problemId}
    and is_sample=0
    order by seq
</select>
```

<a id="sql-problem-listtags"></a>

### listTags · 查询算法标签

```xml
<select id="listTags" resultType="map">
  select id,title from algorithm order by id
</select>
```

<a id="sql-problem-inserttag"></a>

### insertTag · 创建标签

```xml
<insert id="insertTag">
  insert into algorithm(title) values(#{title})
</insert>
```

<a id="sql-problem-updatetag"></a>

### updateTag · 重命名标签

```xml
<update id="updateTag">
  update algorithm set title=#{title} where id=#{tagId}
</update>
```

<a id="sql-problem-deletetag"></a>

### deleteTag · 物理删除标签

```xml
<delete id="deleteTag">
  delete from algorithm where id=#{tagId}
</delete>
```

<a id="sql-problem-listtutorials"></a>

### listTutorials · 查询题解列表

```xml
<select id="listTutorials" resultType="map">
  select id,creator,tutorial_path,publish_time publishTime
    from tutorial
    where problem_id=#{problemId}
    and deleted_at is null
    order by id desc
</select>
```

<a id="sql-problem-inserttutorial"></a>

### insertTutorial · 发布题解，保存正文路径

```xml
<insert id="insertTutorial">
  insert into tutorial(problem_id,creator,tutorial_path,publish_time)
    values(#{problemId},#{userId},#{bodyKey},now(3))
</insert>
```

<a id="sql-problem-tutorialproblem"></a>

### tutorialProblem · 查询题解归属和作者

```xml
<select id="tutorialProblem" resultType="map">
  select problem_id from tutorial where id=#{tutorialId}
</select>
```

<a id="sql-problem-updatetutorial"></a>

### updateTutorial · 更新题解正文路径

```xml
<update id="updateTutorial">
  update tutorial set tutorial_path=#{bodyKey}
    where id=#{tutorialId}
    and creator=#{userId}
    and deleted_at is null
</update>
```

<a id="sql-problem-deletetutorial"></a>

### deleteTutorial · 逻辑删除题解

```xml
<update id="deleteTutorial">
  update tutorial set deleted_at=now(3) where id=#{tutorialId} and (creator=#{userId} or #{role}=2)
</update>
```

<a id="sql-problem-listmakeups"></a>

### listMakeups · 按条件筛选个人补题任务

```xml
<select id="listMakeups" resultType="map">
  select v.contest_id contestId,v.problem_id problemId,p.title,p.difficulty,v.done_at doneAt,v.done_at is not null done
    from v_makeup v
    join problem p on p.id=v.problem_id
    where v.user_id=#{userId}
    and (#{contestId} is null or v.contest_id=#{contestId})
    and (#{difficulty} is null or p.difficulty=#{difficulty})
    order by v.contest_id desc,p.id
</select>
```

<a id="sql-problem-tagids"></a>

### tagIds · 查找题目关联的标签 ID

```xml
<select id="tagIds" resultType="integer">
  select algorithm_id from label where problem_id=#{problemId}
</select>
```

<a id="sql-problem-problems"></a>

### problems · 查询题库或单题，计算权限和通过状态

```xml
<select id="problems" resultType="map">
select * from (
select p.id,p.title,p.creator creatorId,p.difficulty,p.is_public isPublic,p.time_ms timeMs,p.memory_mb memoryMb,
p.tags,if(#{frozen},null,p.submit_cnt) submitCount,if(#{frozen},null,p.pass_rate) passRate,
exists(select 1 from v_effective_submission s where s.user_id=#{uid} and s.problem_id=p.id and s.status=0) passed
from v_problem_detail p where (p.deleted_at is null or #{contestId} is not null)
and (p.is_public=1 or p.creator=#{uid} or exists(
select 1 from contest_problem cp join contest c on cp.contest_id=c.id join register r on c.id=r.contest_id
where cp.problem_id=p.id and r.user_id=#{uid} and r.state='APPROVED' and c.state in ('PUBLISHED','ARCHIVED') and now(3)>=c.contest_begin_time
and (c.is_public=1 or exists(select 1 from `group` g left join membership m on m.group_id=g.id and m.active_user=#{uid}
where g.id=c.group_id and g.deleted_at is null and (g.captain_id=#{uid} or m.id=r.membership_id)))))
<if test="pid!=null">and p.id=#{pid}</if>
<if test="contestId!=null">and exists(select 1 from contest_problem cp where cp.contest_id=#{contestId} and cp.problem_id=p.id)</if>
<if test="keyword!=null">and p.title like concat('%',#{keyword},'%')</if>
<if test="difficulty!=null">and p.difficulty=#{difficulty}</if>
<if test="creatorId!=null">and p.creator=#{creatorId}</if>
<foreach collection="tagIds" item="t" nullable="true">and exists(select 1 from label where problem_id=p.id and algorithm_id=#{t})</foreach>
) q
<if test="passed!=null">where passed=#{passed}</if>
order by <choose><when test="sort=='passRate'">passRate</when><when test="sort=='difficulty'">difficulty</when><when test="sort=='submitCount'">submitCount</when><otherwise>id</otherwise></choose>
<if test="order=='desc'">desc</if>,id
</select>
```

<a id="sql-problem-saveproblem"></a>

### saveProblem · 保存题目及标签

```xml
<select id="saveProblem" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_save_problem(#{pid}, #{creator}, #{title}, #{path}, #{published}, #{difficulty}, #{timeMs}, #{memoryMb}, #{tags})
</select>
```

<a id="sql-problem-replacecases"></a>

### replaceCases · 批量替换样例或隐藏测试点

```xml
<update id="replaceCases">
  CALL sp_replace_cases(#{pid}, #{sample}, #{points})
</update>
```

<a id="mapper-scoring"></a>

## 计分与榜单 · ScoringMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-scoring-problemids) [problemIds](../backend/src/main/resources/mapper/ScoringMapper.xml#L4) | 查询 | 查询需要刷新统计的赛题 | contest_problem | [ScoringService L19](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L19) |
| [SQL](#sql-scoring-listcells) [listCells](../backend/src/main/resources/mapper/ScoringMapper.xml#L8) | 查询 | 生成选手各题成绩明细 | contest、contest_problem、register、v_first、v_valid | [ScoringService L28](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L28) |
| [SQL](#sql-scoring-boardmetadata) [boardMetadata](../backend/src/main/resources/mapper/ScoringMapper.xml#L23) | 查询 | 获取榜单版本、截止时间和结算标记 | contest | [ScoringService L32](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L32) |
| [SQL](#sql-scoring-lockfreezestate) [lockFreezeState](../backend/src/main/resources/mapper/ScoringMapper.xml#L29) | 查询 | 锁定并判断是否需要封榜快照 | contest | [ScoringService L39](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L39) |
| [SQL](#sql-scoring-savesnapshot) [saveSnapshot](../backend/src/main/resources/mapper/ScoringMapper.xml#L36) | 更新 | 写入封榜 JSON | contest | [ScoringService L40](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L40) |
| [SQL](#sql-scoring-frozenboard) [frozenBoard](../backend/src/main/resources/mapper/ScoringMapper.xml#L40) | 查询 | 封榜时读取已有快照 | contest | [ScoringService L46](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L46) |
| [SQL](#sql-scoring-captureratings) [captureRatings](../backend/src/main/resources/mapper/ScoringMapper.xml#L47) | 更新 | 仅首次结算前补齐赛前积分 | contest、register、student、user | [ScoringService L53](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L53) |
| [SQL](#sql-scoring-pendingcontests) [pendingContests](../backend/src/main/resources/mapper/ScoringMapper.xml#L60) | 查询 | 查找待封榜或待结算比赛 | contest | [ScoringService L59](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L59) |
| [SQL](#sql-scoring-locksettlement) [lockSettlement](../backend/src/main/resources/mapper/ScoringMapper.xml#L68) | 查询 | 锁定比赛并检查结算条件 | contest | [ScoringService L79](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L79) |
| [SQL](#sql-scoring-countunfinished) [countUnfinished](../backend/src/main/resources/mapper/ScoringMapper.xml#L76) | 查询 | 检查是否仍有未完成的有效提交 | register、submit | [ScoringService L80](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L80) |
| [SQL](#sql-scoring-listresults) [listResults](../backend/src/main/resources/mapper/ScoringMapper.xml#L86) | 查询 | 读取排名、赛前分、旧积分变化和有效提交情况 | register、v_live_rank、v_valid | [ScoringService L83](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L83) |
| [SQL](#sql-scoring-board) [board](../backend/src/main/resources/mapper/ScoringMapper.xml#L94) | 查询 | 查询实时排名与昵称 | user、v_contest_rank | [ScoringService L27](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L27) |
| [SQL](#sql-scoring-refreshstats) [refreshStats](../backend/src/main/resources/mapper/ScoringMapper.xml#L99) | 过程 | 刷新题目次数和比赛尝试人数 | [sp_refresh_problem_stats](数据库操作与功能对照.md#sp_refresh_problem_stats) | [ScoringService L23](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L23) |
| [SQL](#sql-scoring-finalizecontest) [finalizeContest](../backend/src/main/resources/mapper/ScoringMapper.xml#L103) | 过程 | 按新旧积分差额结算并通知 | [sp_finalize_contest](数据库操作与功能对照.md#sp_finalize_contest) | [ScoringService L118](../backend/src/main/java/cn/sift/service/impl/ScoringService.java#L118) |

<a id="sql-scoring-problemids"></a>

### problemIds · 查询需要刷新统计的赛题

```xml
<select id="problemIds" resultType="integer">
  select problem_id from contest_problem where contest_id=#{contestId} order by problem_id
</select>
```

<a id="sql-scoring-listcells"></a>

### listCells · 生成选手各题成绩明细

```xml
<select id="listCells" resultType="map">
  select r.user_id userId,cp.id seq,cp.problem_id problemId,cp.title,
  (select count(*) from v_valid v where v.contest_id=r.contest_id
    and v.user_id=r.user_id
    and v.problem_id=cp.problem_id
    and (f.id is null or (v.submit_time,v.id)&lt;=(f.submit_time,f.id))) attempts,
  f.id is not null passed,timestampdiff(minute,c.contest_begin_time,f.submit_time) firstMinute,
  f.id=(select ff.id from v_first ff where ff.contest_id=c.id
    and ff.problem_id=cp.problem_id
    order by ff.submit_time,ff.id limit 1) firstBlood
  from register r join contest c on c.id=r.contest_id join contest_problem cp on cp.contest_id=r.contest_id
  left join v_first f on f.contest_id=r.contest_id and f.user_id=r.user_id and f.problem_id=cp.problem_id
  where c.id=#{contestId} and r.state='APPROVED' order by r.user_id,cp.id
</select>
```

<a id="sql-scoring-boardmetadata"></a>

### boardMetadata · 获取榜单版本、截止时间和结算标记

```xml
<select id="boardMetadata" resultType="map">
  select final_version finalVersion,if(#{frozen},timestampadd(minute,-frozen_time,contest_end_time),now(3)) asOf,finalized_at is null provisional
    from contest
    where id=#{contestId}
</select>
```

<a id="sql-scoring-lockfreezestate"></a>

### lockFreezeState · 锁定并判断是否需要封榜快照

```xml
<select id="lockFreezeState" resultType="map">
  select (<include refid="cn.sift.mapper.CommonMapper.freezeWindow"/>)
    and frozen_board is null needed
    from contest c
    where id=#{contestId} for update
</select>
```

<a id="sql-scoring-savesnapshot"></a>

### saveSnapshot · 写入封榜 JSON

```xml
<update id="saveSnapshot">
  update contest set frozen_board=#{snapshot} where id=#{contestId}
</update>
```

<a id="sql-scoring-frozenboard"></a>

### frozenBoard · 封榜时读取已有快照

```xml
<select id="frozenBoard" resultType="map">
  select cast(frozen_board as char) snapshot
    from contest c
    where c.id=#{contestId}
    and <include refid="cn.sift.mapper.CommonMapper.freezeWindow"/>
</select>
```

<a id="sql-scoring-captureratings"></a>

### captureRatings · 仅首次结算前补齐赛前积分

```xml
<update id="captureRatings">
  update register r join contest c on c.id=r.contest_id
    join student s on s.user_id=r.user_id
    join user u on u.id=s.user_id
    set r.rating_before=s.rating
    where c.state='PUBLISHED'
    and c.contest_begin_time&lt;=now(3)
    and r.state in ('APPROVED','INVALID')
    and u.role=0
    and r.rating_before is null
    and c.final_version=0
</update>
```

<a id="sql-scoring-pendingcontests"></a>

### pendingContests · 查找待封榜或待结算比赛

```xml
<select id="pendingContests" resultType="integer">
  select id from contest c where (<include refid="cn.sift.mapper.CommonMapper.freezeWindow"/>
    and frozen_board is null) or (state in ('PUBLISHED','ARCHIVED')
    and contest_end_time&lt;=now(3)
    and finalized_at is null)
    order by contest_end_time,id
</select>
```

<a id="sql-scoring-locksettlement"></a>

### lockSettlement · 锁定比赛并检查结算条件

```xml
<select id="lockSettlement" resultType="map">
  select is_rated,rating_limit,final_version,group_id,finalized_at is null
    and contest_end_time&lt;=now(3)
    and state in ('PUBLISHED','ARCHIVED') ready
    from contest
    where id=#{contestId} for update
</select>
```

<a id="sql-scoring-countunfinished"></a>

### countUnfinished · 检查是否仍有未完成的有效提交

```xml
<select id="countUnfinished" resultType="int">
  select count(*) from submit s join register r on s.user_id=r.user_id
    and s.contest_id=r.contest_id
    where s.contest_id=#{contestId}
    and s.kind='CONTEST'
    and s.eligible=1
    and r.state='APPROVED'
    and s.status>=6
</select>
```

<a id="sql-scoring-listresults"></a>

### listResults · 读取排名、赛前分、旧积分变化和有效提交情况

```xml
<select id="listResults" resultType="map">
  select r.user_id uid,r.state,r.rating_before rating,r.rating_deta oldDelta,v.solved,v.penalty,
  exists(select 1 from v_valid x where x.contest_id=r.contest_id and x.user_id=r.user_id) submitted,
  rank() over(order by v.solved desc,v.penalty) positionNo
  from register r left join v_live_rank v on v.user_id=r.user_id and v.contest_id=r.contest_id
  where r.contest_id=#{contestId} and r.state in ('APPROVED','INVALID') order by r.user_id
</select>
```

<a id="sql-scoring-board"></a>

### board · 查询实时排名与昵称

```xml
<select id="board" resultType="map">
select v.user_id userId,u.nkname nickname,v.solved,v.penalty,v.position_no as `rank`
from v_contest_rank v join user u on u.id=v.user_id where v.contest_id=#{cid} order by v.solved desc,v.penalty,v.user_id
</select>
```

<a id="sql-scoring-refreshstats"></a>

### refreshStats · 刷新题目次数和比赛尝试人数

```xml
<update id="refreshStats">
  CALL sp_refresh_problem_stats(#{pid}, #{cid})
</update>
```

<a id="sql-scoring-finalizecontest"></a>

### finalizeContest · 按新旧积分差额结算并通知

```xml
<update id="finalizeContest">
  CALL sp_finalize_contest(#{cid}, #{version}, #{results})
</update>
```

<a id="mapper-stats"></a>

## 统计分析 · StatsMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-stats-dailypoints) [dailyPoints](../backend/src/main/resources/mapper/StatsMapper.xml#L12) | 查询 | 递归生成日期并计算在队成员日均积分 | membership、problem、v_effective_submission | [StatsServiceImpl L41](../backend/src/main/java/cn/sift/service/impl/StatsServiceImpl.java#L41) |
| [SQL](#sql-stats-makeuptotals) [makeupTotals](../backend/src/main/resources/mapper/StatsMapper.xml#L30) | 查询 | 查询补题总量与完成量 | v_makeup | [StatsServiceImpl L61](../backend/src/main/java/cn/sift/service/impl/StatsServiceImpl.java#L61) |
| [SQL](#sql-stats-teamcontests) [teamContests](../backend/src/main/resources/mapper/StatsMapper.xml#L34) | 查询 | 汇总团队各场比赛和补题数据 | contest、v_live_rank、v_makeup | [StatsServiceImpl L68](../backend/src/main/java/cn/sift/service/impl/StatsServiceImpl.java#L68) |
| [SQL](#sql-stats-contesttotals) [contestTotals](../backend/src/main/resources/mapper/StatsMapper.xml#L45) | 查询 | 汇总比赛人数与平均罚时 | v_live_rank | [StatsServiceImpl L80](../backend/src/main/java/cn/sift/service/impl/StatsServiceImpl.java#L80) |
| [SQL](#sql-stats-statistics) [statistics](../backend/src/main/resources/mapper/StatsMapper.xml#L49) | 过程 | 按相同筛选条件返回六组统计数据 | [sp_get_statistics](数据库操作与功能对照.md#sp_get_statistics) | [StatsServiceImpl L86](../backend/src/main/java/cn/sift/service/impl/StatsServiceImpl.java#L86) |

### 六个结果集的映射

按总览、语言、难度、标签、每日趋势、题目顺序分别映射，避免复用不同列的缓存。

```xml
<resultMap id="summaryRow" type="map" autoMapping="true"/>
<resultMap id="languagesRow" type="map" autoMapping="true"/>
<resultMap id="difficultyRow" type="map" autoMapping="true"/>
<resultMap id="tagsRow" type="map" autoMapping="true"/>
<resultMap id="dailyRow" type="map" autoMapping="true"/>
<resultMap id="problemsRow" type="map" autoMapping="true"/>
```


<a id="sql-stats-dailypoints"></a>

### dailyPoints · 递归生成日期并计算在队成员日均积分

```xml
<select id="dailyPoints" resultType="map">
  with recursive days as (
    select cast(#{begin} as date) d union all select d+interval 1 day from days where d&lt;#{end}
  ), solved as (
    select s.membership_id mid,p.id pid,10*p.difficulty score,min(s.submit_time) ac
    from v_effective_submission s join problem p on p.id=s.problem_id join membership m on m.id=s.membership_id
    where m.group_id=#{groupId} and s.status=0
    group by s.membership_id,p.id
  ), per_member as (
    select d,m.user_id,coalesce(sum(s.score),0) points from days
    join membership m on m.group_id=#{groupId} and m.joined_at&lt;d+interval 1 day
    and (m.left_at is null or m.left_at>=d+interval 1 day)
    left join solved s on s.mid=m.id and s.ac&lt;d+interval 1 day
    group by d,m.user_id
  )
  select d label,avg(points) averagePoints,count(*) members from per_member group by d order by d
</select>
```

<a id="sql-stats-makeuptotals"></a>

### makeupTotals · 查询补题总量与完成量

```xml
<select id="makeupTotals" resultType="map">
  select count(*) total,count(done_at) done from v_makeup where user_id=#{userId}
</select>
```

<a id="sql-stats-teamcontests"></a>

### teamContests · 汇总团队各场比赛和补题数据

```xml
<select id="teamContests" resultType="map">
  select c.id,c.title,avg(l.solved) averageSolved,avg(l.penalty) averagePenalty,
  (select count(*) from v_makeup m where m.contest_id=c.id) requiredCount,
  (select count(done_at) from v_makeup m where m.contest_id=c.id) doneCount
  from contest c left join v_live_rank l on l.contest_id=c.id where c.group_id=#{groupId}
  and c.state in ('PUBLISHED','ARCHIVED') and c.contest_end_time&lt;=now(3)
  and c.contest_end_time>=#{from} and c.contest_end_time&lt;#{to}
    group by c.id
    order by c.contest_end_time desc
</select>
```

<a id="sql-stats-contesttotals"></a>

### contestTotals · 汇总比赛人数与平均罚时

```xml
<select id="contestTotals" resultType="map">
  select count(*) approved,avg(penalty) averagePenalty from v_live_rank where contest_id=#{contestId}
</select>
```

<a id="sql-stats-statistics"></a>

### statistics · 按相同筛选条件返回六组统计数据

```xml
<select id="statistics" resultMap="summaryRow,languagesRow,difficultyRow,tagsRow,dailyRow,problemsRow" useCache="false">
  CALL sp_get_statistics(#{filter.subject}, #{filter.id}, #{filter.keyword}, #{filter.from},
    #{filter.to}, #{filter.contestId}, #{filter.difficulty}, #{tags})
</select>
```

<a id="mapper-submission"></a>

## 代码提交与重判 · SubmissionMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-submission-submissionview) [submissionView](../backend/src/main/resources/mapper/SubmissionMapper.xml#L4) | 片段 | 公共提交列表字段 | submit | [Submission.listSubmissions](#sql-submission-listsubmissions) |
| [SQL](#sql-submission-lockuser) [lockUser](../backend/src/main/resources/mapper/SubmissionMapper.xml#L9) | 查询 | 提交前锁定用户并检查状态 | user | [SubmissionServiceImpl L50](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L50) |
| [SQL](#sql-submission-findduplicate) [findDuplicate](../backend/src/main/resources/mapper/SubmissionMapper.xml#L13) | 查询 | 按用户和请求 ID 检查重复提交 | submit | [SubmissionServiceImpl L51](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L51) |
| [SQL](#sql-submission-lockmembership) [lockMembership](../backend/src/main/resources/mapper/SubmissionMapper.xml#L17) | 查询 | 锁定当前入队记录 | membership | [SubmissionServiceImpl L62](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L62) |
| [SQL](#sql-submission-lockproblem) [lockProblem](../backend/src/main/resources/mapper/SubmissionMapper.xml#L21) | 查询 | 锁定待提交题目 | problem | [SubmissionServiceImpl L73](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L73) |
| [SQL](#sql-submission-listsubmissions) [listSubmissions](../backend/src/main/resources/mapper/SubmissionMapper.xml#L25) | 查询 | 按用户、题目、比赛等检索提交 | submit | [SubmissionServiceImpl L104](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L104) |
| [SQL](#sql-submission-findsubmission) [findSubmission](../backend/src/main/resources/mapper/SubmissionMapper.xml#L35) | 查询 | 读取单次提交详情 | v_submission_detail | [SubmissionServiceImpl L110](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L110) |
| [SQL](#sql-submission-sourcekey) [sourceKey](../backend/src/main/resources/mapper/SubmissionMapper.xml#L39) | 查询 | 查询源码路径和提交者 | submit | [SubmissionServiceImpl L119](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L119) |
| [SQL](#sql-submission-findcontest) [findContest](../backend/src/main/resources/mapper/SubmissionMapper.xml#L43) | 查询 | 查找重判提交的比赛及类型 | submit | [SubmissionServiceImpl L128](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L128) |
| [SQL](#sql-submission-contestsubmissions) [contestSubmissions](../backend/src/main/resources/mapper/SubmissionMapper.xml#L47) | 查询 | 获取整场待重判的赛中提交 | submit | [SubmissionServiceImpl L138](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L138) |
| [SQL](#sql-submission-invalidatesettlement) [invalidateSettlement](../backend/src/main/resources/mapper/SubmissionMapper.xml#L51) | 更新 | 作废原结算时间 | contest | [SubmissionServiceImpl L144](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L144) |
| [SQL](#sql-submission-submitcode) [submitCode](../backend/src/main/resources/mapper/SubmissionMapper.xml#L55) | 过程 | 检查提交间隔、语言、报名、补题资格和比赛时间并写入提交 | [sp_submit_code](数据库操作与功能对照.md#sp_submit_code) | [SubmissionServiceImpl L78](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L78) |
| [SQL](#sql-submission-rejudge) [rejudge](../backend/src/main/resources/mapper/SubmissionMapper.xml#L59) | 过程 | 递增版本并刷新统计 | [sp_rejudge](数据库操作与功能对照.md#sp_rejudge) | [SubmissionServiceImpl L146](../backend/src/main/java/cn/sift/service/impl/SubmissionServiceImpl.java#L146) |

<a id="sql-submission-submissionview"></a>

### submissionView · 公共提交列表字段

```xml
<sql id="submissionView">
  select s.id,s.user_id userId,s.problem_id problemId,s.contest_id contestId,s.kind,s.lang,s.status,s.submit_time submitTime,s.version_no versionNo
    from submit s
</sql>
```

<a id="sql-submission-lockuser"></a>

### lockUser · 提交前锁定用户并检查状态

```xml
<select id="lockUser" resultType="map">
  select status from user where id=#{userId} and status&lt;>2 and deleted_at is null for update
</select>
```

<a id="sql-submission-findduplicate"></a>

### findDuplicate · 按用户和请求 ID 检查重复提交

```xml
<select id="findDuplicate" resultType="map">
  select * from submit where user_id=#{userId} and request_id=#{requestId}
</select>
```

<a id="sql-submission-lockmembership"></a>

### lockMembership · 锁定当前入队记录

```xml
<select id="lockMembership" resultType="map">
  select id from membership where active_user=#{userId} for update
</select>
```

<a id="sql-submission-lockproblem"></a>

### lockProblem · 锁定待提交题目

```xml
<select id="lockProblem" resultType="map">
  select id from problem where id=#{problemId} for update
</select>
```

<a id="sql-submission-listsubmissions"></a>

### listSubmissions · 按用户、题目、比赛等检索提交

```xml
<select id="listSubmissions" resultType="map">
  <include refid="submissionView"/> where s.user_id=#{userId}
    and (#{problemId} is null or s.problem_id=#{problemId})
    and (#{contestId} is null or s.contest_id=#{contestId})
    and (#{kind} is null or kind=#{kind})
    and (#{status} is null or status=#{status})
    and (#{language} is null or lang=#{language})
    order by s.id desc
</select>
```

<a id="sql-submission-findsubmission"></a>

### findSubmission · 读取单次提交详情

```xml
<select id="findSubmission" resultType="map">
  select * from v_submission_detail where id=#{submissionId}
</select>
```

<a id="sql-submission-sourcekey"></a>

### sourceKey · 查询源码路径和提交者

```xml
<select id="sourceKey" resultType="map">
  select user_id,submit_code_path from submit where id=#{submissionId}
</select>
```

<a id="sql-submission-findcontest"></a>

### findContest · 查找重判提交的比赛及类型

```xml
<select id="findContest" resultType="map">
  select contest_id,kind from submit where id=#{submissionId}
</select>
```

<a id="sql-submission-contestsubmissions"></a>

### contestSubmissions · 获取整场待重判的赛中提交

```xml
<select id="contestSubmissions" resultType="integer">
  select id from submit where contest_id=#{contestId} and kind='CONTEST' order by id
</select>
```

<a id="sql-submission-invalidatesettlement"></a>

### invalidateSettlement · 作废原结算时间

```xml
<update id="invalidateSettlement">
  update contest set finalized_at=null where id=#{contestId}
</update>
```

<a id="sql-submission-submitcode"></a>

### submitCode · 检查提交间隔、语言、报名、补题资格和比赛时间并写入提交

```xml
<select id="submitCode" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_submit_code(#{uid}, #{pid}, #{cid}, #{sourceKey}, #{lang}, #{kind}, #{mid}, #{requestId}, #{eligible})
</select>
```

<a id="sql-submission-rejudge"></a>

### rejudge · 递增版本并刷新统计

```xml
<select id="rejudge" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_rejudge(#{sid}, #{cid})
</select>
```

<a id="mapper-team"></a>

## 团队与成员 · TeamMapper

| 方法 | 类型 | 对应功能 | 表、视图或过程 | 调用或引用位置 |
|---|---|---|---|---|
| [SQL](#sql-team-searchstudents) [searchStudents](../backend/src/main/resources/mapper/TeamMapper.xml#L4) | 查询 | 检索学生及是否未入队 | student、user | [TeamServiceImpl L40](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L40) |
| [SQL](#sql-team-searchteachers) [searchTeachers](../backend/src/main/resources/mapper/TeamMapper.xml#L16) | 查询 | 检索可选教师 | teacher、user | [TeamServiceImpl L46](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L46) |
| [SQL](#sql-team-insertteam) [insertTeam](../backend/src/main/resources/mapper/TeamMapper.xml#L27) | 插入 | 创建团队并设置队长 | group | [TeamServiceImpl L54](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L54) |
| [SQL](#sql-team-renameteam) [renameTeam](../backend/src/main/resources/mapper/TeamMapper.xml#L31) | 更新 | 队长修改团队名 | group | [TeamServiceImpl L62](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L62) |
| [SQL](#sql-team-lockcaptain) [lockCaptain](../backend/src/main/resources/mapper/TeamMapper.xml#L35) | 查询 | 锁定团队核对队长 | group | [TeamServiceImpl L67](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L67) |
| [SQL](#sql-team-lockstudent) [lockStudent](../backend/src/main/resources/mapper/TeamMapper.xml#L39) | 查询 | 锁定并检查学生资格 | student、user | [TeamServiceImpl L71](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L71) |
| [SQL](#sql-team-countactivemembers) [countActiveMembers](../backend/src/main/resources/mapper/TeamMapper.xml#L47) | 查询 | 统计当前在队人数 | membership | [TeamServiceImpl L80](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L80) |
| [SQL](#sql-team-lockactiveteam) [lockActiveTeam](../backend/src/main/resources/mapper/TeamMapper.xml#L51) | 查询 | 申请前锁定有效团队 | group | [TeamServiceImpl L111](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L111) |
| [SQL](#sql-team-insertapplication) [insertApplication](../backend/src/main/resources/mapper/TeamMapper.xml#L55) | 插入 | 提交入队申请 | group_apply | [TeamServiceImpl L112](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L112) |
| [SQL](#sql-team-pendingapplications) [pendingApplications](../backend/src/main/resources/mapper/TeamMapper.xml#L59) | 查询 | 列出待审核申请和学生资料 | group_apply、student、user | [TeamServiceImpl L119](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L119) |
| [SQL](#sql-team-findapplicant) [findApplicant](../backend/src/main/resources/mapper/TeamMapper.xml#L69) | 查询 | 按申请和团队查申请人 | group_apply | [TeamServiceImpl L130](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L130) |
| [SQL](#sql-team-counteligibleteachers) [countEligibleTeachers](../backend/src/main/resources/mapper/TeamMapper.xml#L73) | 查询 | 检查新队长是否为有效教师 | teacher、user | [TeamServiceImpl L144](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L144) |
| [SQL](#sql-team-transfercaptain) [transferCaptain](../backend/src/main/resources/mapper/TeamMapper.xml#L81) | 更新 | 转让队长 | group | [TeamServiceImpl L145](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L145) |
| [SQL](#sql-team-countunfinishedcontests) [countUnfinishedContests](../backend/src/main/resources/mapper/TeamMapper.xml#L85) | 查询 | 检查是否有未完结的团队比赛 | contest | [TeamServiceImpl L151](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L151) |
| [SQL](#sql-team-lockmember) [lockMember](../backend/src/main/resources/mapper/TeamMapper.xml#L89) | 查询 | 锁定待离队学生 | student | [TeamServiceImpl L157](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L157) |
| [SQL](#sql-team-lockteam) [lockTeam](../backend/src/main/resources/mapper/TeamMapper.xml#L93) | 查询 | 锁定团队信息 | group | [TeamServiceImpl L159](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L159) |
| [SQL](#sql-team-endmembership) [endMembership](../backend/src/main/resources/mapper/TeamMapper.xml#L97) | 更新 | 结束当前入队期间 | membership | [TeamServiceImpl L161](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L161) |
| [SQL](#sql-team-deletememberdrafts) [deleteMemberDrafts](../backend/src/main/resources/mapper/TeamMapper.xml#L101) | 更新 | 逻辑删除离队成员相关比赛草稿 | contest | [TeamServiceImpl L162](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L162) |
| [SQL](#sql-team-memberids) [memberIds](../backend/src/main/resources/mapper/TeamMapper.xml#L105) | 查询 | 查询全体在队学生 | student | [TeamServiceImpl L172](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L172) |
| [SQL](#sql-team-closeteamapplications) [closeTeamApplications](../backend/src/main/resources/mapper/TeamMapper.xml#L109) | 更新 | 解散时关闭团队待审申请 | group_apply | [TeamServiceImpl L173](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L173) |
| [SQL](#sql-team-deleteteamdrafts) [deleteTeamDrafts](../backend/src/main/resources/mapper/TeamMapper.xml#L113) | 更新 | 逻辑删除团队比赛草稿 | contest | [TeamServiceImpl L174](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L174) |
| [SQL](#sql-team-deleteteam) [deleteTeam](../backend/src/main/resources/mapper/TeamMapper.xml#L117) | 更新 | 逻辑删除团队 | group | [TeamServiceImpl L175](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L175) |
| [SQL](#sql-team-teams) [teams](../backend/src/main/resources/mapper/TeamMapper.xml#L121) | 查询 | 查询团队列表或详情及人数 | group、membership、user | [TeamServiceImpl L24](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L24)、[TeamServiceImpl L31](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L31) |
| [SQL](#sql-team-members) [members](../backend/src/main/resources/mapper/TeamMapper.xml#L126) | 查询 | 查询成员积分、排名及补题进度 | v_makeup、v_team_member、v_team_score | [StatsServiceImpl L65](../backend/src/main/java/cn/sift/service/impl/StatsServiceImpl.java#L65)、[TeamServiceImpl L102](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L102) |
| [SQL](#sql-team-jointeam) [joinTeam](../backend/src/main/resources/mapper/TeamMapper.xml#L133) | 过程 | 添加成员并关闭待审核申请 | [sp_join_team](数据库操作与功能对照.md#sp_join_team) | [TeamServiceImpl L85](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L85) |
| [SQL](#sql-team-reviewapplication) [reviewApplication](../backend/src/main/resources/mapper/TeamMapper.xml#L137) | 过程 | 审核入队，同意时调用入队过程 | [sp_review_application](数据库操作与功能对照.md#sp_review_application) | [TeamServiceImpl L123](../backend/src/main/java/cn/sift/service/impl/TeamServiceImpl.java#L123) |

<a id="sql-team-searchstudents"></a>

### searchStudents · 检索学生及是否未入队

```xml
<select id="searchStudents" resultType="map">
  select u.id userId,u.name,s.stu_id stuId,s.school
    from student s
    join user u on u.id=s.user_id
    where u.role=0
    and u.status&lt;>2
    and u.deleted_at is null
    and (#{unassigned}=0 or s.group_id is null)
    and concat(u.name,s.stu_id,s.school) like concat('%',#{keyword},'%')
    order by u.id
</select>
```

<a id="sql-team-searchteachers"></a>

### searchTeachers · 检索可选教师

```xml
<select id="searchTeachers" resultType="map">
  select u.id userId,u.name,t.teacher_id teacherId,t.school
    from teacher t
    join user u on u.id=t.user_id
    where role=1
    and status=0
    and deleted_at is null
    and concat(u.name,t.teacher_id) like concat('%',#{keyword},'%')
    order by u.id
</select>
```

<a id="sql-team-insertteam"></a>

### insertTeam · 创建团队并设置队长

```xml
<insert id="insertTeam">
  insert into `group`(name,captain_id) values(#{name},#{captainId})
</insert>
```

<a id="sql-team-renameteam"></a>

### renameTeam · 队长修改团队名

```xml
<update id="renameTeam">
  update `group` set name=#{name} where id=#{groupId} and captain_id=#{captainId} and deleted_at is null
</update>
```

<a id="sql-team-lockcaptain"></a>

### lockCaptain · 锁定团队核对队长

```xml
<select id="lockCaptain" resultType="map">
  select captain_id from `group` where id=#{groupId} and deleted_at is null for update
</select>
```

<a id="sql-team-lockstudent"></a>

### lockStudent · 锁定并检查学生资格

```xml
<select id="lockStudent" resultType="map">
  select s.group_id,u.status from student s
    join user u on s.user_id=u.id
    where s.user_id=#{userId}
    and u.role=0
    and u.deleted_at is null for update
</select>
```

<a id="sql-team-countactivemembers"></a>

### countActiveMembers · 统计当前在队人数

```xml
<select id="countActiveMembers" resultType="int">
  select count(*) from membership where group_id=#{groupId} and left_at is null
</select>
```

<a id="sql-team-lockactiveteam"></a>

### lockActiveTeam · 申请前锁定有效团队

```xml
<select id="lockActiveTeam" resultType="map">
  select id from `group` where id=#{groupId} and deleted_at is null for update
</select>
```

<a id="sql-team-insertapplication"></a>

### insertApplication · 提交入队申请

```xml
<insert id="insertApplication">
  insert into group_apply(group_id,user_id) values(#{groupId},#{userId})
</insert>
```

<a id="sql-team-pendingapplications"></a>

### pendingApplications · 列出待审核申请和学生资料

```xml
<select id="pendingApplications" resultType="map">
  select a.id,a.user_id userId,u.name,s.stu_id stuId,s.school
    from group_apply a
    join user u on u.id=a.user_id
    join student s on s.user_id=u.id
    where a.group_id=#{groupId}
    and a.state='PENDING'
    order by a.id
</select>
```

<a id="sql-team-findapplicant"></a>

### findApplicant · 按申请和团队查申请人

```xml
<select id="findApplicant" resultType="map">
  select user_id from group_apply where id=#{applicationId} and group_id=#{groupId}
</select>
```

<a id="sql-team-counteligibleteachers"></a>

### countEligibleTeachers · 检查新队长是否为有效教师

```xml
<select id="countEligibleTeachers" resultType="int">
  select count(*) from teacher t join user u on u.id=t.user_id
    where t.user_id=#{teacherId}
    and u.role=1
    and status=0
    and deleted_at is null
</select>
```

<a id="sql-team-transfercaptain"></a>

### transferCaptain · 转让队长

```xml
<update id="transferCaptain">
  update `group` set captain_id=#{teacherId} where id=#{groupId}
</update>
```

<a id="sql-team-countunfinishedcontests"></a>

### countUnfinishedContests · 检查是否有未完结的团队比赛

```xml
<select id="countUnfinishedContests" resultType="int">
  select count(*) from contest where group_id=#{groupId} and state='PUBLISHED' and contest_end_time>now(3)
</select>
```

<a id="sql-team-lockmember"></a>

### lockMember · 锁定待离队学生

```xml
<select id="lockMember" resultType="map">
  select user_id from student where user_id=#{userId} and group_id=#{groupId} for update
</select>
```

<a id="sql-team-lockteam"></a>

### lockTeam · 锁定团队信息

```xml
<select id="lockTeam" resultType="map">
  select id from `group` where id=#{groupId} for update
</select>
```

<a id="sql-team-endmembership"></a>

### endMembership · 结束当前入队期间

```xml
<update id="endMembership">
  update membership set left_at=now(3) where active_user=#{userId} and group_id=#{groupId}
</update>
```

<a id="sql-team-deletememberdrafts"></a>

### deleteMemberDrafts · 逻辑删除离队成员相关比赛草稿

```xml
<update id="deleteMemberDrafts">
  update contest set deleted_at=now(3) where group_id=#{groupId} and creator=#{userId} and state='DRAFT'
</update>
```

<a id="sql-team-memberids"></a>

### memberIds · 查询全体在队学生

```xml
<select id="memberIds" resultType="integer">
  select user_id from student where group_id=#{groupId} order by user_id
</select>
```

<a id="sql-team-closeteamapplications"></a>

### closeTeamApplications · 解散时关闭团队待审申请

```xml
<update id="closeTeamApplications">
  update group_apply set state='CLOSED' where group_id=#{groupId} and state='PENDING'
</update>
```

<a id="sql-team-deleteteamdrafts"></a>

### deleteTeamDrafts · 逻辑删除团队比赛草稿

```xml
<update id="deleteTeamDrafts">
  update contest set deleted_at=now(3) where group_id=#{groupId} and state='DRAFT'
</update>
```

<a id="sql-team-deleteteam"></a>

### deleteTeam · 逻辑删除团队

```xml
<update id="deleteTeam">
  update `group` set deleted_at=now(3) where id=#{groupId}
</update>
```

<a id="sql-team-teams"></a>

### teams · 查询团队列表或详情及人数

```xml
<select id="teams" resultType="map">
select g.id,g.name,g.captain_id captainId,g.capacity,u.nkname captain,1+(select count(*) from membership m where m.group_id=g.id and left_at is null) memberCount
from `group` g join user u on u.id=g.captain_id where g.deleted_at is null and g.name like concat('%',#{keyword},'%') order by g.id
</select>
```

<a id="sql-team-members"></a>

### members · 查询成员积分、排名及补题进度

```xml
<select id="members" resultType="map">
select t.user_id userId,m.nickname,t.points,m.joined_at joinedAt,rank() over(order by t.points desc) as `rank`,
(select count(*) from v_makeup v where v.membership_id=m.id) total,(select count(*) from v_makeup v where v.membership_id=m.id and done_at is not null) done
from v_team_score t join v_team_member m on m.user_id=t.user_id and m.group_id=t.group_id
    where t.group_id=#{gid} order by t.points desc,t.user_id
</select>
```

<a id="sql-team-jointeam"></a>

### joinTeam · 添加成员并关闭待审核申请

```xml
<update id="joinTeam">
  CALL sp_join_team(#{gid}, #{uid}, #{actor}, NULL)
</update>
```

<a id="sql-team-reviewapplication"></a>

### reviewApplication · 审核入队，同意时调用入队过程

```xml
<select id="reviewApplication" resultType="int" affectData="true" flushCache="true" useCache="false">
  CALL sp_review_application(#{state}, #{actor}, #{aid}, #{gid})
</select>
```

<a id="database-sql"></a>

## 数据库对象原文

下面嵌入完整安装文件。文件中的 DROP 和 CREATE 会替换同名对象。已有数据库请先阅读[升级说明](数据库改造说明.md)，测试请使用临时库。

<details>
<summary>队列初值与 7 个计分视图</summary>

[02_views.sql](02_views.sql)

```sql
INSERT INTO queue_control(id,paused) VALUES(1,0);

-- Effective contest submissions after the latest judging result.
CREATE VIEW v_valid AS
 SELECT s.* FROM submit s JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
 JOIN contest c ON c.id=s.contest_id
 WHERE s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED'
 AND c.state IN ('PUBLISHED','ARCHIVED') AND s.submit_time>=c.contest_begin_time
 AND s.submit_time<c.contest_end_time AND s.status BETWEEN 0 AND 5;

CREATE VIEW v_first AS
 SELECT a.contest_id,a.user_id,a.problem_id,a.submit_time,a.id
 FROM v_valid a LEFT JOIN v_valid b ON b.contest_id=a.contest_id AND b.user_id=a.user_id
 AND b.problem_id=a.problem_id AND b.status=0 AND (b.submit_time<a.submit_time
 OR (b.submit_time=a.submit_time AND b.id<a.id))
 WHERE a.status=0 AND b.id IS NULL;

CREATE VIEW v_penalty AS
 SELECT f.contest_id,f.user_id,f.problem_id,
 TIMESTAMPDIFF(MINUTE,c.contest_begin_time,f.submit_time)+20*COUNT(w.id) AS minutes_used
 FROM v_first f JOIN contest c ON c.id=f.contest_id
 LEFT JOIN v_valid w ON w.contest_id=f.contest_id AND w.user_id=f.user_id
 AND w.problem_id=f.problem_id AND w.status BETWEEN 1 AND 5
 AND (w.submit_time<f.submit_time OR (w.submit_time=f.submit_time AND w.id<f.id))
 GROUP BY f.contest_id,f.user_id,f.problem_id,c.contest_begin_time,f.submit_time;

CREATE VIEW v_live_rank AS
 SELECT r.contest_id,r.user_id,COUNT(p.problem_id) solved,COALESCE(SUM(p.minutes_used),0) penalty
 FROM `register` r LEFT JOIN v_penalty p ON p.contest_id=r.contest_id AND p.user_id=r.user_id
 JOIN contest c ON c.id=r.contest_id
 WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED')
 GROUP BY r.contest_id,r.user_id;

CREATE VIEW v_problem_people AS
 SELECT contest_id,problem_id,COUNT(DISTINCT user_id) tried,
 COUNT(DISTINCT IF(status=0,user_id,NULL)) passed FROM v_valid GROUP BY contest_id,problem_id;

CREATE VIEW v_team_score AS
 SELECT m.group_id,m.user_id,COALESCE(SUM(CASE p.difficulty WHEN 1 THEN 10 WHEN 2 THEN 20 WHEN 3 THEN 30 ELSE 0 END),0) points
 FROM membership m LEFT JOIN problem p ON EXISTS (
 SELECT 1 FROM submit s LEFT JOIN `register` r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
 LEFT JOIN contest c ON c.id=s.contest_id
 WHERE s.membership_id=m.id AND s.problem_id=p.id AND s.status=0 AND s.eligible=1
 AND (s.contest_id IS NULL OR (r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED'))))
 WHERE m.left_at IS NULL GROUP BY m.group_id,m.user_id;

CREATE VIEW v_makeup AS
 SELECT r.user_id,r.contest_id,cp.problem_id,r.membership_id,MIN(s.submit_time) AS done_at
 FROM `register` r JOIN contest c ON c.id=r.contest_id
 JOIN membership m ON m.id=r.membership_id AND m.group_id=c.group_id AND m.left_at IS NULL
 JOIN contest_problem cp ON cp.contest_id=c.id
 LEFT JOIN v_first f ON f.contest_id=c.id AND f.user_id=r.user_id AND f.problem_id=cp.problem_id
 LEFT JOIN submit s ON s.contest_id=c.id AND s.user_id=r.user_id AND s.problem_id=cp.problem_id
 AND s.kind='MAKEUP' AND s.status=0 AND s.eligible=1 AND s.membership_id=m.id
 WHERE r.state='APPROVED' AND c.state IN ('PUBLISHED','ARCHIVED') AND c.makeup_open=1 AND f.id IS NULL
 GROUP BY r.user_id,r.contest_id,cp.problem_id,r.membership_id;
```

</details>

<details>
<summary>10 个扩展视图</summary>

[02_views_extra.sql](02_views_extra.sql)

```sql
-- SIFT: read models. Existing seven scoring views must already exist.
SET NAMES utf8mb4;

CREATE OR REPLACE VIEW v_user_detail AS
SELECT u.id,u.username,u.name,u.nkname nickname,u.profile,u.role,u.status,
       CASE u.role WHEN 0 THEN s.school WHEN 1 THEN t.school END school,
       IF(u.role=0,s.stu_id,NULL) stuId,IF(u.role=1,t.teacher_id,NULL) teacherId,
       IF(u.role=0,s.rating,NULL) rating,s.group_id groupId,
       COALESCE(s.school,t.school,'') search_school
FROM user u LEFT JOIN student s ON s.user_id=u.id LEFT JOIN teacher t ON t.user_id=u.id
WHERE u.deleted_at IS NULL;

-- Includes practice and makeup. v_valid has stricter contest time and kind filters.
CREATE OR REPLACE VIEW v_effective_submission AS
SELECT s.id,s.user_id,s.problem_id,s.contest_id,s.submit_time,s.lang,s.status,s.kind,s.membership_id
FROM submit s WHERE s.eligible=1 AND s.status BETWEEN 0 AND 5
 AND (s.contest_id IS NULL OR EXISTS (
   SELECT 1 FROM register r JOIN contest c ON c.id=r.contest_id
   WHERE r.user_id=s.user_id AND r.contest_id=s.contest_id AND r.state='APPROVED'
     AND c.state IN ('PUBLISHED','ARCHIVED')));

CREATE OR REPLACE VIEW v_team_member AS
SELECT m.id,m.group_id,g.name group_name,m.user_id,m.joined_at,u.nkname nickname,s.stu_id
FROM membership m JOIN `group` g ON g.id=m.group_id
JOIN student s ON s.user_id=m.user_id JOIN user u ON u.id=m.user_id
WHERE m.left_at IS NULL AND g.deleted_at IS NULL;

CREATE OR REPLACE VIEW v_problem_detail AS
SELECT p.id,p.creator,p.title,p.difficulty,p.is_public,p.time_ms,p.memory_mb,p.deleted_at,
       p.submit_cnt,p.pass_cnt/NULLIF(p.submit_cnt,0) pass_rate,
       (SELECT GROUP_CONCAT(a.title ORDER BY a.id) FROM algorithm a
        JOIN label l ON l.algorithm_id=a.id WHERE l.problem_id=p.id) tags
FROM problem p;

CREATE OR REPLACE VIEW v_contest_detail AS
SELECT c.id,c.creator creatorId,c.title,c.group_id groupId,IF(c.is_public,'PUBLIC','PRIVATE') visibility,
 c.frozen_time frozenTime,c.register_begin_time registerBeginTime,c.register_end_time registerEndTime,
 c.contest_begin_time contestBeginTime,c.contest_end_time contestEndTime,c.is_rated isRated,
 c.rating_limit ratingLimit,c.makeup_open makeupOpen,c.state,c.final_version finalVersion,c.finalized_at finalizedAt,
 CASE WHEN c.state<>'PUBLISHED' THEN c.state WHEN NOW(3)<c.register_begin_time THEN 'UPCOMING'
      WHEN NOW(3)<c.register_end_time THEN 'REGISTERING' WHEN NOW(3)<c.contest_begin_time THEN 'WAITING'
      WHEN NOW(3)<c.contest_end_time THEN 'RUNNING' ELSE 'ENDED' END phase
FROM contest c WHERE c.deleted_at IS NULL;

CREATE OR REPLACE VIEW v_submission_detail AS
SELECT s.id,s.user_id userId,s.problem_id problemId,s.contest_id contestId,s.kind,s.lang,s.status,
 s.submit_time submitTime,s.version_no versionNo,j.diagnostic,
 (SELECT MAX(time_ms) FROM judge_case WHERE submit_id=s.id AND version_no=s.version_no) timeMs,
 (SELECT MAX(memory_kb) FROM judge_case WHERE submit_id=s.id AND version_no=s.version_no) memoryKb
FROM submit s LEFT JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no;

CREATE OR REPLACE VIEW v_contest_rank AS
SELECT v.*, RANK() OVER(PARTITION BY contest_id ORDER BY solved DESC,penalty) position_no FROM v_live_rank v;

CREATE OR REPLACE VIEW v_user_daily_stats AS
SELECT user_id,DATE(submit_time) stat_date,COUNT(*) submit_count,SUM(status=0) accepted_count,
 COUNT(DISTINCT IF(status=0,problem_id,NULL)) solved_count
FROM v_effective_submission GROUP BY user_id,DATE(submit_time);

CREATE OR REPLACE VIEW v_judge_monitor AS
SELECT n.id,n.node_name,n.heartbeat_at,IFNULL(n.heartbeat_at>=NOW(3)-INTERVAL 30 SECOND,0) online,
 q.paused,COUNT(IF(j.status=7,1,NULL)) running_count,COUNT(IF(j.status BETWEEN 0 AND 5,1,NULL)) finished_count,
 COUNT(IF(j.status=8,1,NULL)) failed_count
FROM judge_node n JOIN queue_control q ON q.id=1 LEFT JOIN judge_job j ON j.node_id=n.id
GROUP BY n.id,n.node_name,n.heartbeat_at,q.paused;

CREATE OR REPLACE VIEW v_problem_export AS
SELECT id,title,creator,desc_path,difficulty,time_ms,memory_mb,is_public,
 (SELECT JSON_ARRAYAGG(a.title) FROM label l JOIN algorithm a ON a.id=l.algorithm_id
  WHERE l.problem_id=p.id) tag_names
FROM problem p WHERE deleted_at IS NULL;
```

</details>

<details>
<summary>17 个存储过程</summary>

[03_procedures.sql](03_procedures.sql)

```sql
SET NAMES utf8mb4;
-- The caller owns the transaction. Result sets carry IDs and business outcomes.
DELIMITER $$

DROP PROCEDURE IF EXISTS sp_create_user$$
CREATE PROCEDURE sp_create_user(p_username VARCHAR(32),p_name VARCHAR(10),p_nick VARCHAR(10),
 p_hash VARCHAR(100),p_role INT,p_no VARCHAR(20),p_school VARCHAR(20))
BEGIN
  DECLARE uid INT;
  DECLARE sid VARCHAR(20) DEFAULT IF(p_role=0,p_no,NULL);
  SELECT id INTO uid FROM queue_control WHERE id=1 FOR UPDATE;
  IF p_username=sid OR EXISTS(SELECT 1 FROM user WHERE username IN(p_username,sid) FOR UPDATE)
    OR EXISTS(SELECT 1 FROM student WHERE stu_id IN(p_username,sid) FOR UPDATE) THEN
    SELECT 0 AS created;
  ELSE
    INSERT INTO user(username,name,nkname,pwd,role) VALUES(p_username,p_name,p_nick,p_hash,p_role);
    SET uid=LAST_INSERT_ID();
    CASE p_role
      WHEN 0 THEN INSERT INTO student(user_id,stu_id,school) VALUES(uid,p_no,p_school);
      WHEN 1 THEN INSERT INTO teacher(user_id,teacher_id,school) VALUES(uid,p_no,p_school);
      WHEN 2 THEN INSERT INTO admin(user_id) VALUES(uid);
    END CASE;
    SELECT uid AS created;
  END IF;
END$$

-- Password matching happens in Java under the same user row lock.
DROP PROCEDURE IF EXISTS sp_record_login$$
CREATE PROCEDURE sp_record_login(p_uid INT,p_key VARCHAR(32),p_ip VARCHAR(45),p_result VARCHAR(24))
BEGIN
  DECLARE failures INT;
  DECLARE retry_at DATETIME(3);
  IF p_result='SUCCESS' THEN
    UPDATE user SET failed_count=0,locked_until=NULL,last_login_at=NOW(3),last_ip=p_ip WHERE id=p_uid;
  ELSEIF p_uid IS NOT NULL AND p_result='BAD_CREDENTIALS' THEN
    SELECT IF(locked_until IS NULL,failed_count+1,1) INTO failures FROM user WHERE id=p_uid FOR UPDATE;
    IF failures>=3 THEN
      SET retry_at=NOW(3)+INTERVAL 15 MINUTE;
      SET p_result='LOCKED';
    END IF;
    UPDATE user SET failed_count=failures,locked_until=retry_at WHERE id=p_uid;
  END IF;
  INSERT INTO login_log(user_id,identifier,ip,result) VALUES(p_uid,p_key,p_ip,p_result);
  SELECT p_result AS outcome,retry_at AS retryAt;
END$$

DROP PROCEDURE IF EXISTS sp_join_team$$
CREATE PROCEDURE sp_join_team(p_gid INT,p_uid INT,p_actor INT,p_application INT)
BEGIN
  DECLARE mid INT;
  DECLARE owner_id INT;
  DECLARE available INT;
  SELECT s.user_id INTO available FROM student s JOIN user u ON u.id=s.user_id
    WHERE s.user_id=p_uid AND s.group_id IS NULL AND u.status<>2 AND u.role=0 AND u.deleted_at IS NULL FOR UPDATE;
  SELECT captain_id INTO owner_id FROM `group` WHERE id=p_gid AND deleted_at IS NULL FOR UPDATE;
  IF available IS NULL OR NOT (owner_id <=> p_actor) OR owner_id IS NULL
    OR (SELECT COUNT(*) FROM membership WHERE group_id=p_gid AND left_at IS NULL FOR UPDATE)>=399 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='团队或学生不可用';
  END IF;
  INSERT INTO membership(group_id,user_id) VALUES(p_gid,p_uid);
  SET mid=LAST_INSERT_ID();
  UPDATE group_apply SET state='CLOSED',reviewed_at=NOW(3) WHERE user_id=p_uid AND state='PENDING';
  IF p_application IS NULL THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
      VALUES(p_uid,'TEAM',CONCAT('join',mid),CONCAT('已加入团队 #',p_gid),p_gid);
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_review_application$$
CREATE PROCEDURE sp_review_application(p_state VARCHAR(16),p_actor INT,p_aid INT,p_gid INT)
BEGIN
  DECLARE applicant INT;
  SELECT user_id INTO applicant FROM group_apply WHERE id=p_aid AND group_id=p_gid AND state='PENDING' FOR UPDATE;
  IF applicant IS NULL OR p_state NOT IN ('APPROVED','REJECTED')
    OR NOT EXISTS(SELECT 1 FROM `group` WHERE id=p_gid AND captain_id=p_actor AND deleted_at IS NULL FOR UPDATE) THEN
    SELECT 0 AS reviewed;
  ELSE
    UPDATE group_apply SET state=p_state,reviewed_at=NOW(3),reviewer=p_actor WHERE id=p_aid;
    IF p_state='APPROVED' THEN CALL sp_join_team(p_gid,applicant,p_actor,p_aid); END IF;
    SELECT 1 AS reviewed;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_save_problem$$
CREATE PROCEDURE sp_save_problem(p_id INT,p_creator INT,p_title VARCHAR(20),p_path VARCHAR(100),
 p_public BOOLEAN,p_diff INT,p_ms INT,p_mb INT,p_tags JSON)
BEGIN
  IF p_id IS NULL THEN
    INSERT INTO problem(creator,title,desc_path,is_public,difficulty,time_ms,memory_mb)
      VALUES(p_creator,p_title,p_path,p_public,p_diff,p_ms,p_mb);
    SET p_id=LAST_INSERT_ID();
  ELSE
    IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE) THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='题目不存在或作者不符';
    END IF;
    UPDATE problem SET title=p_title,desc_path=p_path,is_public=p_public,difficulty=p_diff,time_ms=p_ms,memory_mb=p_mb
      WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL;
    DELETE FROM label WHERE problem_id=p_id;
  END IF;
  INSERT INTO label(problem_id,algorithm_id)
    SELECT p_id,t.tag FROM JSON_TABLE(p_tags,'$[*]' COLUMNS(tag INT PATH '$')) t;
  SELECT p_id AS problemId;
END$$

DROP PROCEDURE IF EXISTS sp_replace_cases$$
CREATE PROCEDURE sp_replace_cases(p_id INT,p_sample BOOLEAN,p_rows JSON)
BEGIN
  DELETE FROM test_case WHERE problem_id=p_id AND is_sample=p_sample;
  INSERT INTO test_case(problem_id,seq,is_sample,input_path,output_path)
    SELECT p_id,t.seq,p_sample,t.infile_path,t.outfile_path FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
      seq INT PATH '$.seq',infile_path VARCHAR(100) PATH '$.input',outfile_path VARCHAR(100) PATH '$.output')) t;
END$$

-- Import has already staged the private problem and its files in this transaction.
DROP PROCEDURE IF EXISTS sp_import_problem$$
CREATE PROCEDURE sp_import_problem(p_id INT,p_creator INT,p_public BOOLEAN)
BEGIN
  IF NOT EXISTS(SELECT 1 FROM problem WHERE id=p_id AND creator=p_creator AND deleted_at IS NULL FOR UPDATE)
    OR NOT EXISTS(SELECT 1 FROM test_case WHERE problem_id=p_id AND is_sample=0) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='导入题目缺少隐藏测试点';
  END IF;
  UPDATE problem SET is_public=p_public WHERE id=p_id;
END$$

DROP PROCEDURE IF EXISTS sp_publish_contest$$
CREATE PROCEDURE sp_publish_contest(p_cid INT,p_actor INT)
BEGIN
  DECLARE available_count INT;
  SELECT COUNT(*) INTO available_count FROM contest_problem cp JOIN problem p ON p.id=cp.problem_id
    WHERE cp.contest_id=p_cid AND p.deleted_at IS NULL AND (p.is_public=1 OR p.creator=p_actor)
      AND EXISTS(SELECT 1 FROM test_case t WHERE t.problem_id=p.id AND t.is_sample=0) FOR UPDATE;
  UPDATE contest SET state='PUBLISHED'
    WHERE id=p_cid AND creator=p_actor AND state='DRAFT' AND deleted_at IS NULL AND NOW(3)<register_end_time
      AND available_count>0 AND available_count=(SELECT COUNT(*) FROM contest_problem WHERE contest_id=p_cid)
      AND EXISTS(SELECT 1 FROM contest_lang WHERE contest_id=p_cid);
  SELECT ROW_COUNT() AS published;
END$$

DROP PROCEDURE IF EXISTS sp_review_registration$$
CREATE PROCEDURE sp_review_registration(p_state VARCHAR(16),p_reason VARCHAR(200),p_cid INT,p_uid INT,p_admin BOOLEAN)
BEGIN
  IF p_admin THEN UPDATE contest SET finalized_at=NULL WHERE id=p_cid; END IF;
  UPDATE register SET state=p_state,invalid_reason=IF(p_state='INVALID',p_reason,NULL)
    WHERE contest_id=p_cid AND user_id=p_uid AND
      ((p_admin AND ((state='APPROVED' AND p_state='INVALID') OR (state='INVALID' AND p_state='APPROVED')))
       OR (NOT p_admin AND state='PENDING' AND p_state IN ('APPROVED','REJECTED')));
  SELECT ROW_COUNT() AS reviewed;
END$$

DROP PROCEDURE IF EXISTS sp_submit_code$$
CREATE PROCEDURE sp_submit_code(p_uid INT,p_pid INT,p_cid INT,p_source VARCHAR(100),p_lang INT,
 p_kind VARCHAR(12),p_mid INT,p_request CHAR(36),p_eligible BOOLEAN)
BEGIN
  -- The caller holds the user lock and compares source content for request replays.
  IF EXISTS(SELECT 1 FROM submit WHERE user_id=p_uid AND submit_time>NOW(3)-INTERVAL 5 SECOND) THEN
    SELECT -1 AS created;
  ELSEIF p_cid IS NOT NULL AND (
    NOT EXISTS(SELECT 1 FROM contest_lang WHERE contest_id=p_cid AND lang=p_lang)
    OR NOT EXISTS(SELECT 1 FROM register WHERE contest_id=p_cid AND user_id=p_uid AND state='APPROVED')) THEN
    SELECT 0 AS created;
  ELSEIF p_kind='MAKEUP' AND NOT EXISTS(SELECT 1 FROM v_makeup WHERE contest_id=p_cid
      AND problem_id=p_pid AND user_id=p_uid AND membership_id=p_mid) THEN
    SELECT 0 AS created;
  ELSEIF p_kind='CONTEST' AND NOT EXISTS(SELECT 1 FROM contest WHERE id=p_cid AND state='PUBLISHED'
            AND NOW(3)>=contest_begin_time AND NOW(3)<contest_end_time FOR UPDATE) THEN
    SELECT 0 AS created;
  ELSE
    INSERT INTO submit(user_id,problem_id,contest_id,submit_code_path,lang,kind,membership_id,request_id,eligible)
      VALUES(p_uid,p_pid,p_cid,p_source,p_lang,p_kind,p_mid,p_request,p_eligible);
    SELECT LAST_INSERT_ID() AS created;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_refresh_problem_stats$$
CREATE PROCEDURE sp_refresh_problem_stats(p_pid INT,p_cid INT)
BEGIN
  DECLARE locked_id INT;
  DECLARE total,passed_count INT;
  SELECT id INTO locked_id FROM problem WHERE id=p_pid FOR UPDATE;
  IF locked_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='题目不存在'; END IF;
  SELECT COUNT(*),COALESCE(SUM(status=0),0) INTO total,passed_count
    FROM v_effective_submission WHERE problem_id=p_pid;
  UPDATE problem SET submit_cnt=total,pass_cnt=passed_count WHERE id=p_pid;
  IF p_cid<>0 THEN
    UPDATE contest_problem cp LEFT JOIN v_problem_people v ON cp.contest_id=v.contest_id AND cp.problem_id=v.problem_id
      SET cp.submit_cnt=COALESCE(v.tried,0),cp.pass_cnt=COALESCE(v.passed,0)
      WHERE cp.contest_id=p_cid AND cp.problem_id=p_pid;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_rejudge$$
CREATE PROCEDURE sp_rejudge(p_sid INT,p_cid INT)
BEGIN
  DECLARE pid INT;
  UPDATE submit SET version_no=version_no+1,status=6 WHERE id=p_sid AND status NOT IN(6,7);
  IF ROW_COUNT()=1 THEN
    SELECT problem_id INTO pid FROM submit WHERE id=p_sid;
    CALL sp_refresh_problem_stats(pid,p_cid);
    SELECT 1 AS queued;
  ELSE
    SELECT 0 AS queued;
  END IF;
END$$

DROP PROCEDURE IF EXISTS sp_claim_judge_job$$
CREATE PROCEDURE sp_claim_judge_job(p_node VARCHAR(60))
BEGIN
  DECLARE is_paused INT DEFAULT 1;
  DECLARE sid,ver,nid,locked_id INT;
  SELECT paused INTO is_paused FROM queue_control WHERE id=1 FOR SHARE;
  IF is_paused=0 THEN
    SELECT id INTO nid FROM judge_node WHERE node_name=p_node;
    IF nid IS NOT NULL THEN
      SELECT submit_id,version_no INTO sid,ver FROM judge_job FORCE INDEX(idx_job_claim)
        WHERE status=6 ORDER BY queued_at,submit_id LIMIT 1 FOR UPDATE SKIP LOCKED;
    END IF;
  END IF;
  IF sid IS NOT NULL THEN
    SELECT s.id INTO locked_id FROM submit s
      WHERE s.id=sid AND s.version_no=ver AND s.status=6 FOR UPDATE;
    IF locked_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='评测任务与提交版本不符'; END IF;
    UPDATE judge_job SET status=7,attempt=attempt+1,node_id=nid,started_at=NOW(3),
      lease_until=NOW(3)+INTERVAL 60 SECOND,diagnostic=NULL
      WHERE submit_id=sid AND version_no=ver;
    UPDATE submit SET status=7 WHERE id=sid;
  END IF;
  SELECT s.id,s.version_no,j.node_id,j.attempt,s.problem_id,s.contest_id,s.lang,s.submit_code_path,p.time_ms,p.memory_mb
    FROM submit s JOIN problem p ON p.id=s.problem_id JOIN judge_job j ON j.submit_id=s.id AND j.version_no=s.version_no
    WHERE s.id=sid AND j.version_no=ver FOR UPDATE OF s,j;
END$$

DROP PROCEDURE IF EXISTS sp_finish_judge_job$$
CREATE PROCEDURE sp_finish_judge_job(p_sid INT,p_ver INT,p_attempt INT,p_node INT,p_verdict INT,p_cases JSON)
finish: BEGIN
  DECLARE pid,cid,outcome INT;
  DECLARE hint VARCHAR(1000);
  SELECT s.problem_id,s.contest_id INTO pid,cid FROM judge_job j JOIN submit s
    ON s.id=j.submit_id AND s.version_no=j.version_no
    WHERE j.submit_id=p_sid AND j.version_no=p_ver AND j.attempt=p_attempt AND j.node_id=p_node
      AND j.lease_until>NOW(3) AND j.status=7 AND s.status=7 FOR UPDATE;
  IF pid IS NULL THEN LEAVE finish; END IF;
  IF p_verdict NOT IN (0,1,2,3,4,5,8) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='无效评测状态'; END IF;
  SET outcome=IF(p_verdict=8 AND p_attempt<3,6,p_verdict);
  IF p_verdict<>8 THEN
    INSERT INTO judge_case(submit_id,version_no,case_id,status,time_ms,memory_kb)
      SELECT p_sid,p_ver,t.cid,t.verdict,t.ms,t.kb FROM JSON_TABLE(p_cases,'$[*]' COLUMNS(
        cid INT PATH '$.caseId',verdict INT PATH '$.status',ms INT PATH '$.timeMs',kb INT PATH '$.memoryKb')) t
        JOIN test_case tc ON tc.id=t.cid AND tc.problem_id=pid;
    IF ROW_COUNT()<>JSON_LENGTH(p_cases) THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='测试点不属于该题'; END IF;
  END IF;
  SET hint=CASE outcome WHEN 8 THEN '隔离评测服务异常，请联系管理员重测'
    WHEN 5 THEN '编译失败，请检查语法及入口类' WHEN 0 THEN NULL WHEN 6 THEN NULL
    ELSE CONCAT('首个失败点 #',JSON_LENGTH(p_cases)) END;
  UPDATE judge_job SET status=outcome,lease_until=NULL,finished_at=IF(outcome=6,NULL,NOW(3)),diagnostic=hint
    WHERE submit_id=p_sid AND version_no=p_ver;
  UPDATE submit SET status=outcome WHERE id=p_sid AND version_no=p_ver;
  IF outcome<>6 THEN CALL sp_refresh_problem_stats(pid,cid); END IF;
END$$

-- RatingPolicy supplies deltas. Apply only the difference from the prior settlement.
DROP PROCEDURE IF EXISTS sp_finalize_contest$$
CREATE PROCEDURE sp_finalize_contest(p_cid INT,p_version INT,p_rows JSON)
BEGIN
  DECLARE current_rating,old_delta,actual_delta INT;
  IF EXISTS(SELECT 1 FROM submit s JOIN register r ON r.user_id=s.user_id AND r.contest_id=s.contest_id
      WHERE s.contest_id=p_cid AND s.kind='CONTEST' AND s.eligible=1 AND r.state='APPROVED' AND s.status>=6) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仍有未完成的评测';
  END IF;
  UPDATE contest SET final_version=p_version,finalized_at=NOW(3),makeup_open=(group_id IS NOT NULL)
    WHERE id=p_cid AND final_version=p_version-1 AND finalized_at IS NULL
      AND state IN ('PUBLISHED','ARCHIVED') AND contest_end_time<=NOW(3);
  IF ROW_COUNT()<>1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='比赛结算版本失效'; END IF;
  BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE uid,delta,position_no,solved_num,minutes_used INT;
    DECLARE why VARCHAR(24);
    DECLARE results_cursor CURSOR FOR
      SELECT t.* FROM JSON_TABLE(p_rows,'$[*]' COLUMNS(
        participant INT PATH '$.uid',change_by INT PATH '$.delta' DEFAULT '0' ON EMPTY,
        reason VARCHAR(24) PATH '$.reason',ranking INT PATH '$.positionNo',
        solved INT PATH '$.solved',penalty INT PATH '$.penalty')) t ORDER BY t.participant;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=TRUE;
    OPEN results_cursor;
    apply_scores: LOOP
      FETCH results_cursor INTO uid,delta,why,position_no,solved_num,minutes_used;
      IF done THEN LEAVE apply_scores; END IF;
      SELECT COALESCE(rating_deta,0) INTO old_delta FROM register WHERE contest_id=p_cid AND user_id=uid FOR UPDATE;
      IF done THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='报名记录缺失'; END IF;
      SET actual_delta=COALESCE(delta,0);
      IF actual_delta<>old_delta THEN
        SELECT rating INTO current_rating FROM student WHERE user_id=uid FOR UPDATE;
        IF done THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='积分记录缺失'; END IF;
        SET actual_delta=GREATEST(old_delta-current_rating,actual_delta);
        UPDATE student SET rating=current_rating+actual_delta-old_delta WHERE user_id=uid;
      END IF;
      UPDATE register SET rating_deta=actual_delta,rating_reason=why,final_rank=position_no,
        solved=solved_num,penalty=minutes_used WHERE contest_id=p_cid AND user_id=uid;
      INSERT INTO message(reciver,kind,event_key,content,target_id)
        VALUES(uid,'RESULT',CONCAT(p_cid,'-',p_version),CONCAT('比赛 #',p_cid,' 已结算，评分变化 ',actual_delta),p_cid)
        ON DUPLICATE KEY UPDATE id=message.id;
    END LOOP;
    CLOSE results_cursor;
  END;
END$$

DROP PROCEDURE IF EXISTS sp_send_announcement$$
CREATE PROCEDURE sp_send_announcement(p_sender INT,p_content VARCHAR(200),p_event VARCHAR(96))
BEGIN
  IF NOT EXISTS(SELECT 1 FROM user WHERE id=p_sender AND role=2 AND deleted_at IS NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仅管理员可发布公告';
  END IF;
  INSERT INTO message(reciver,kind,sender,content,event_key)
    SELECT id,'ANNOUNCEMENT',p_sender,p_content,p_event FROM user WHERE deleted_at IS NULL
    ON DUPLICATE KEY UPDATE id=message.id;
  SELECT COUNT(*) AS recipients FROM message WHERE kind='ANNOUNCEMENT' AND event_key=p_event;
END$$

-- Six result sets in StatsMapper order. A temporary table is scoped to this connection.
DROP PROCEDURE IF EXISTS sp_get_statistics$$
CREATE PROCEDURE sp_get_statistics(p_subject VARCHAR(16),p_id INT,p_keyword TEXT,p_from DATETIME(6),
 p_to DATETIME(6),p_cid INT,p_diff INT,p_tags JSON)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    DROP TEMPORARY TABLE IF EXISTS sift_stats_rows;
    RESIGNAL;
  END;
  CREATE TEMPORARY TABLE sift_stats_rows AS
    SELECT s.user_id,s.problem_id,s.status,s.submit_time,s.lang,p.difficulty
    FROM v_effective_submission s JOIN problem p ON p.id=s.problem_id
    WHERE ((p_subject='users' AND s.user_id=p_id)
      OR (p_subject='teams' AND EXISTS(SELECT 1 FROM membership m
          WHERE m.id=s.membership_id AND m.group_id=p_id AND m.left_at IS NULL))
      OR (p_subject='problems' AND s.problem_id=p_id)
      OR (p_subject='contests' AND s.contest_id=p_id AND s.kind='CONTEST'))
      AND p.title LIKE CONCAT('%',p_keyword,'%')
      AND (p_from IS NULL OR s.submit_time>=p_from) AND (p_to IS NULL OR s.submit_time<p_to)
      AND (p_cid IS NULL OR s.contest_id=p_cid) AND (p_diff IS NULL OR p.difficulty=p_diff)
      AND NOT EXISTS(SELECT 1 FROM JSON_TABLE(p_tags,'$[*]' COLUMNS(tag INT PATH '$')) t
                     WHERE NOT EXISTS(SELECT 1 FROM label WHERE problem_id=p.id AND algorithm_id=t.tag));
  SELECT COUNT(*) submissions,COUNT(IF(status=0,1,NULL)) accepted,COUNT(DISTINCT IF(status=0,problem_id,NULL)) solved,
    COUNT(DISTINCT user_id) tried,COUNT(DISTINCT IF(status=0,user_id,NULL)) passed,
    SUM(status=0)/NULLIF(COUNT(*),0) passRate FROM sift_stats_rows;
  SELECT lang,COUNT(*) amount FROM sift_stats_rows GROUP BY lang ORDER BY lang;
  SELECT difficulty,COUNT(DISTINCT problem_id) solved FROM sift_stats_rows WHERE status=0 GROUP BY difficulty;
  SELECT a.title,COUNT(DISTINCT l.problem_id) solved FROM label l JOIN algorithm a ON a.id=l.algorithm_id
    WHERE l.problem_id IN(SELECT problem_id FROM sift_stats_rows WHERE status=0) GROUP BY a.id;
  IF p_subject='users' AND p_keyword='' AND p_from IS NULL AND p_to IS NULL AND p_cid IS NULL
    AND p_diff IS NULL AND JSON_LENGTH(p_tags)=0 THEN
    SELECT stat_date label,submit_count submissions,accepted_count accepted FROM v_user_daily_stats
      WHERE user_id=p_id ORDER BY stat_date;
  ELSE
    SELECT DATE(submit_time) label,COUNT(*) submissions,SUM(status=0) accepted FROM sift_stats_rows
      GROUP BY DATE(submit_time) ORDER BY label;
  END IF;
  SELECT problem_id problemId,COUNT(*) submissions,SUM(status=0) accepted,COUNT(DISTINCT user_id) tried,
    COUNT(DISTINCT IF(status=0,user_id,NULL)) passed,MIN(IF(status=0,submit_time,NULL)) firstAc
    FROM sift_stats_rows GROUP BY problem_id ORDER BY problem_id;
  DROP TEMPORARY TABLE sift_stats_rows;
END$$
DELIMITER ;
```

</details>

<details>
<summary>9 个触发器</summary>

[04_triggers.sql](04_triggers.sql)

```sql
SET NAMES utf8mb4;
DELIMITER $$

DROP TRIGGER IF EXISTS trg_user_disable_cleanup$$
CREATE TRIGGER trg_user_disable_cleanup AFTER UPDATE ON user FOR EACH ROW
BEGIN
  IF OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL THEN
    UPDATE group_apply SET state='CLOSED',reviewed_at=NOW(3) WHERE user_id=NEW.id AND state='PENDING';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_membership_join$$
CREATE TRIGGER trg_membership_join AFTER INSERT ON membership FOR EACH ROW
BEGIN
  IF NEW.left_at IS NULL THEN
    UPDATE student SET group_id=NEW.group_id WHERE user_id=NEW.user_id;
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_membership_leave$$
CREATE TRIGGER trg_membership_leave AFTER UPDATE ON membership FOR EACH ROW
BEGIN
  IF OLD.left_at IS NULL AND NEW.left_at IS NOT NULL THEN
    UPDATE student SET group_id=NULL WHERE user_id=OLD.user_id AND group_id=OLD.group_id;
  END IF;
END$$

-- Preserve soft deletion, score refresh and draft publication.
DROP TRIGGER IF EXISTS trg_problem_before_edit$$
CREATE TRIGGER trg_problem_before_edit BEFORE UPDATE ON problem FOR EACH ROW
BEGIN
  IF (NEW.title<>OLD.title OR NEW.desc_path<>OLD.desc_path OR NEW.difficulty<>OLD.difficulty
      OR NEW.time_ms<>OLD.time_ms OR NEW.memory_mb<>OLD.memory_mb)
     AND (EXISTS(SELECT 1 FROM submit WHERE problem_id=OLD.id)
       OR EXISTS(SELECT 1 FROM contest_problem cp JOIN contest c ON c.id=cp.contest_id
                 WHERE cp.problem_id=OLD.id AND c.state<>'DRAFT')) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='已使用的题目不可修改';
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_contest_cancel$$
CREATE TRIGGER trg_contest_cancel AFTER UPDATE ON contest FOR EACH ROW
BEGIN
  IF OLD.state<>'CANCELLED' AND NEW.state='CANCELLED' THEN
    INSERT INTO message(reciver,content,kind,event_key,target_id)
      SELECT user_id,'比赛已取消','REGISTRATION',CONCAT('cancel',contest_id),contest_id
      FROM register WHERE contest_id=NEW.id ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_submit_enqueue$$
CREATE TRIGGER trg_submit_enqueue AFTER INSERT ON submit FOR EACH ROW
BEGIN
  IF NEW.status=6 THEN
    INSERT INTO judge_job(submit_id,version_no) VALUES(NEW.id,NEW.version_no);
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_submit_rejudge$$
CREATE TRIGGER trg_submit_rejudge AFTER UPDATE ON submit FOR EACH ROW
BEGIN
  IF NEW.version_no=OLD.version_no+1 AND NEW.status=6 THEN
    INSERT INTO judge_job(submit_id,version_no) VALUES(NEW.id,NEW.version_no);
  END IF;
END$$

-- Recovery writes status 8 without a worker verdict. Only notify for accepted worker completions.
DROP TRIGGER IF EXISTS trg_judge_finish_notify$$
CREATE TRIGGER trg_judge_finish_notify AFTER UPDATE ON judge_job FOR EACH ROW
BEGIN
  IF OLD.status=7 AND OLD.lease_until>NOW(3) AND NEW.status IN (0,1,2,3,4,5,8) THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
      SELECT user_id,'RESULT',CONCAT('job-',NEW.submit_id,'-',NEW.version_no),
             CONCAT('提交 #',NEW.submit_id,' 已评测，状态 ',NEW.status),NEW.submit_id
      FROM submit WHERE id=NEW.submit_id AND version_no=NEW.version_no
      ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$

DROP TRIGGER IF EXISTS trg_application_notify$$
CREATE TRIGGER trg_application_notify AFTER UPDATE ON group_apply FOR EACH ROW
BEGIN
  IF OLD.state='PENDING' AND NEW.state IN ('REJECTED','APPROVED') THEN
    INSERT INTO message(reciver,kind,event_key,content,target_id)
    VALUES(NEW.user_id,'TEAM',CONCAT(IF(NEW.state='APPROVED','approve','reject'),NEW.id),
      IF(NEW.state='APPROVED',CONCAT('已加入团队 #',NEW.group_id),'入队申请未通过'),NEW.group_id)
    ON DUPLICATE KEY UPDATE id=message.id;
  END IF;
END$$
DELIMITER ;
```

</details>

