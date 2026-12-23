package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface AccountMapper {
  Map<String, Object> recordLogin(
      @Param("uid") Integer uid,
      @Param("key") String key,
      @Param("ip") String ip,
      @Param("result") String result);

  int createUser(
      @Param("username") String username,
      @Param("name") String name,
      @Param("nickname") String nickname,
      @Param("hash") String hash,
      @Param("role") Integer role,
      @Param("identityNo") String identityNo,
      @Param("school") String school);

  int countAdmins();

  int countProblems();

  int insertSample(
      @Param("userId") Integer userId,
      @Param("title") String title,
      @Param("descriptionKey") String descriptionKey);

  Map<String, Object> lockRegistration();

  int insertStudent(
      @Param("userId") Integer userId,
      @Param("studentNumber") String studentNumber,
      @Param("school") String school);

  int insertTeacher(
      @Param("userId") Integer userId,
      @Param("teacherNumber") String teacherNumber,
      @Param("school") String school);

  List<Map<String, Object>> lockLogin(@Param("identifier") String identifier);

  Map<String, Object> findUser(@Param("userId") Integer userId);

  int updateProfile(
      @Param("nickname") String nickname,
      @Param("profile") String profile,
      @Param("userId") Integer userId);

  String lockPassword(@Param("userId") Integer userId);

  int updatePassword(@Param("passwordHash") String passwordHash, @Param("userId") Integer userId);

  List<Map<String, Object>> listUsers(
      @Param("role") Integer role,
      @Param("status") Integer status,
      @Param("keyword") String keyword,
      @Param("school") String school);

  int updateStatus(@Param("status") Integer status, @Param("userId") Integer userId);

  int deleteUser(@Param("userId") Integer userId);

  Map<String, Object> lockRole(@Param("userId") Integer userId);

  int countOtherAdmins(@Param("userId") Integer userId);

  int countMemberships(@Param("userId") Integer userId);

  int countOwnedTeams(@Param("userId") Integer userId);

  int countOpenContests(@Param("userId") Integer userId);

  int updateDetails(
      @Param("name") String name,
      @Param("nickname") String nickname,
      @Param("profile") String profile,
      @Param("userId") Integer userId);

  int updateSchool(
      @Param("school") String school,
      @Param("userId") Integer userId,
      @Param("student") boolean student);

  int countApplications(@Param("userId") Integer userId);

  int countUsername(@Param("username") String username);

  int countStudent(@Param("userId") Integer userId);

  int updateStudent(
      @Param("studentNumber") String studentNumber,
      @Param("school") String school,
      @Param("userId") Integer userId);

  int countTeacher(@Param("userId") Integer userId);

  int updateTeacher(
      @Param("teacherNumber") String teacherNumber,
      @Param("school") String school,
      @Param("userId") Integer userId);

  int ensureAdmin(@Param("userId") Integer userId);

  int updateRole(@Param("role") Integer role, @Param("userId") Integer userId);

  List<Map<String, Object>> listAuditLogs(
      @Param("userId") Integer userId, @Param("action") String action);

  List<Map<String, Object>> listLoginLogs(@Param("userId") Integer userId);
}
