package cn.sift.service.impl;

import jakarta.servlet.http.HttpSession;
import jakarta.servlet.http.HttpSessionAttributeListener;
import jakarta.servlet.http.HttpSessionBindingEvent;
import jakarta.servlet.http.HttpSessionEvent;
import jakarta.servlet.http.HttpSessionListener;
import java.util.Objects;
import java.util.Set;
import org.springframework.stereotype.Component;

@Component
class Sessions implements HttpSessionAttributeListener, HttpSessionListener {
  static final Set<HttpSession> active = java.util.concurrent.ConcurrentHashMap.newKeySet();

  public void attributeAdded(HttpSessionBindingEvent e) {
    if (e.getName().equals("uid")) active.add(e.getSession());
  }

  public void sessionDestroyed(HttpSessionEvent e) {
    active.remove(e.getSession());
  }

  static void expire(int uid) {
    for (var s : active)
      try {
        if (Objects.equals(uid, s.getAttribute("uid"))) s.invalidate();
      } catch (IllegalStateException ignored) {
      }
  }
}
