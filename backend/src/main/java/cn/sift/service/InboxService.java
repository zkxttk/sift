package cn.sift.service;

import cn.sift.dto.InboxRequests.*;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

public interface InboxService {
  Object messages(String kind, boolean unread);

  Object message(int mid);

  Object unread();

  Object all();

  Object readOne(int mid);

  Object drop(int mid);

  Object send(Announcement a);

  SseEmitter stream();

  Object summary();

  Object errors();

  Object pause(Pause p);
}
