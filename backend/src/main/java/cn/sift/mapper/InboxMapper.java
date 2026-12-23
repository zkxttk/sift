package cn.sift.mapper;

import java.util.List;
import java.util.Map;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface InboxMapper {
  int sendAnnouncement(
      @Param("sender") Integer sender,
      @Param("content") String content,
      @Param("event") String event);

  List<Map<String, Object>> listMessages(
      @Param("userId") Integer userId, @Param("kind") String kind, @Param("unread") boolean unread);

  Map<String, Object> findMessage(
      @Param("userId") Integer userId, @Param("messageId") Integer messageId);

  int countUnread(@Param("userId") Integer userId);

  int markAllRead(@Param("userId") Integer userId);

  int markRead(@Param("userId") Integer userId, @Param("messageId") Integer messageId);

  int deleteMessage(@Param("userId") Integer userId, @Param("messageId") Integer messageId);

  int insertReminders();

  int latestMessageId(@Param("userId") Integer userId);

  Map<String, Object> queueSummary();

  int countRecentSubmissions();

  List<Map<String, Object>> listNodes();

  int queuePaused();

  List<Map<String, Object>> recentFailures();

  int updateQueue(@Param("paused") boolean paused);
}
