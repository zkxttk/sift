package cn.sift;

import static org.junit.jupiter.api.Assertions.*;

import cn.sift.dto.StatsFilter;
import java.time.Instant;
import java.util.*;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.builder.xml.XMLMapperBuilder;
import org.apache.ibatis.session.Configuration;
import org.junit.jupiter.api.Test;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;
import org.springframework.web.bind.annotation.RequestMapping;

/** Run without a database. Verify the mapper contracts and the public HTTP surface. */
class ArchitectureTest {
  private final PathMatchingResourcePatternResolver resources =
      new PathMatchingResourcePatternResolver();

  @Test
  void everyMapperMethodHasAnXmlStatementWithNamedParameters() throws Exception {
    var config = new Configuration();
    var xml = resources.getResources("classpath:mapper/*.xml");
    assertTrue(xml.length > 0);
    for (var file : xml) {
      try (var in = file.getInputStream()) {
        new XMLMapperBuilder(in, config, file.getFilename(), config.getSqlFragments()).parse();
      }
    }
    var interfaces = resources.getResources("classpath:cn/sift/mapper/*Mapper.class");
    assertEquals(interfaces.length, xml.length);
    for (var file : interfaces) {
      var type = Class.forName("cn.sift.mapper." + file.getFilename().replace(".class", ""));
      assertTrue(type.isInterface());
      assertTrue(config.hasMapper(type), type.getName());
      for (var method : type.getDeclaredMethods()) {
        var id = type.getName() + "." + method.getName();
        var statement = config.getMappedStatement(id);
        assertEquals(type.getSimpleName() + ".xml", statement.getResource(), id);
        var params = new HashMap<String, Object>();
        for (var arg : method.getParameters()) {
          var name = arg.getAnnotation(Param.class).value();
          params.put(name, example(arg.getType()));
        }
        var bound = statement.getBoundSql(params);
        for (var binding : bound.getParameterMappings()) {
          String key = binding.getProperty();
          assertTrue(
              bound.hasAdditionalParameter(key) || params.containsKey(key.split("\\.")[0]),
              id + " : " + key);
        }
      }
    }
  }

  private Object example(Class<?> type) {
    if (type == StatsFilter.class)
      return new StatsFilter("teams", 1, "", Instant.EPOCH, Instant.now(), 1, 2, List.of(1, 2));
    if (type == List.class) return List.of(1, 2);
    if (type == String.class) return "test";
    if (type == Boolean.class || type == boolean.class) return true;
    return 1;
  }

  @Test
  void controllersKeepExistingHttpRoutesAndOnlyDependOnServices() throws Exception {
    var actual = new TreeSet<String>();
    for (var resource : resources.getResources("classpath:cn/sift/controller/*Controller.class")) {
      var type =
          Class.forName("cn.sift.controller." + resource.getFilename().replace(".class", ""));
      for (var field : type.getDeclaredFields()) {
        assertEquals("cn.sift.service", field.getType().getPackageName());
        assertTrue(field.getType().isInterface());
      }
      var prefix = type.getAnnotation(RequestMapping.class).value()[0];
      for (var method : type.getDeclaredMethods()) {
        var mapping = AnnotatedElementUtils.findMergedAnnotation(method, RequestMapping.class);
        if (mapping == null) continue;
        for (var path : mapping.path())
          for (var verb : mapping.method()) {
            assertTrue(actual.add(verb + " " + prefix + path), method.getName());
          }
      }
    }
    var expected =
        """
DELETE /api/v1/contests/{cid}
DELETE /api/v1/me
DELETE /api/v1/messages/{mid}
DELETE /api/v1/problems/{pid}
DELETE /api/v1/tags/{tag}
DELETE /api/v1/teams/{gid}
DELETE /api/v1/teams/{gid}/members/{uid}
DELETE /api/v1/tutorials/{tid}
DELETE /api/v1/users/{uid}
GET /api/v1/auth/csrf
GET /api/v1/contests
GET /api/v1/contests/{cid}
GET /api/v1/contests/{cid}/board
GET /api/v1/contests/{cid}/export
GET /api/v1/contests/{cid}/problems
GET /api/v1/contests/{cid}/problems/{pid}
GET /api/v1/contests/{cid}/registrations
GET /api/v1/logs/{type}
GET /api/v1/me
GET /api/v1/me/makeups
GET /api/v1/me/ratings
GET /api/v1/messages
GET /api/v1/messages/stream
GET /api/v1/messages/unread-count
GET /api/v1/messages/{mid}
GET /api/v1/monitor/errors
GET /api/v1/monitor/summary
GET /api/v1/problems
GET /api/v1/problems/export
GET /api/v1/problems/import
GET /api/v1/problems/{pid}
GET /api/v1/problems/{pid}/cases
GET /api/v1/problems/{pid}/tutorials
GET /api/v1/stats/{subject}/{id}
GET /api/v1/students/import
GET /api/v1/students/search
GET /api/v1/submissions
GET /api/v1/submissions/{sid}
GET /api/v1/submissions/{sid}/source
GET /api/v1/tags
GET /api/v1/teachers
GET /api/v1/teams
GET /api/v1/teams/{gid}
GET /api/v1/teams/{gid}/applications
GET /api/v1/teams/{gid}/members
GET /api/v1/users
GET /api/v1/users/{uid}
PATCH /api/v1/me
PATCH /api/v1/teams/{gid}
PATCH /api/v1/users/{uid}
POST /api/v1/announcements
POST /api/v1/auth/login
POST /api/v1/auth/logout
POST /api/v1/auth/register
POST /api/v1/contests
POST /api/v1/contests/{cid}/actions
POST /api/v1/contests/{cid}/invitations
POST /api/v1/contests/{cid}/registrations
POST /api/v1/contests/{cid}/rejudge
POST /api/v1/problems
POST /api/v1/problems/import
POST /api/v1/problems/{pid}/tutorials
POST /api/v1/students/import
POST /api/v1/submissions
POST /api/v1/submissions/{sid}/rejudge
POST /api/v1/tags
POST /api/v1/teams
POST /api/v1/teams/{gid}/applications
POST /api/v1/teams/{gid}/members
POST /api/v1/users
PUT /api/v1/admin/contests/{cid}/rating
PUT /api/v1/contests/{cid}
PUT /api/v1/contests/{cid}/registrations/{uid}
PUT /api/v1/me/password
PUT /api/v1/messages/read-all
PUT /api/v1/messages/{mid}/read
PUT /api/v1/monitor/queue
PUT /api/v1/problems/{pid}
PUT /api/v1/problems/{pid}/cases
PUT /api/v1/tags/{tag}
PUT /api/v1/teams/{gid}/applications/{aid}
PUT /api/v1/teams/{gid}/captain
PUT /api/v1/tutorials/{tid}
PUT /api/v1/users/{uid}/role
PUT /api/v1/users/{uid}/status
""";
    assertEquals(new TreeSet<>(expected.lines().toList()), actual);
  }
}
