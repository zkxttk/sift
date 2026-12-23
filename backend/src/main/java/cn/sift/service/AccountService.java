package cn.sift.service;

import cn.sift.dto.AccountRequests.*;
import org.springframework.security.web.csrf.CsrfToken;

public interface AccountService {
  Object csrf(CsrfToken token);

  Object register(User u);

  Object add(User u);

  Object login(Login l);

  Object logout();

  Object me();

  Object profile(Profile p);

  Object password(Password p);

  Object users(String keyword, Integer role, Integer status, String school);

  Object user(int uid);

  Object status(int uid, State st);

  Object remove(Integer uid);

  Object modify(int uid, UserPatch p);

  Object role(int uid, Role p);

  Object logs(String type, Integer userId, String action);

  void bootstrap(String pw);

  int create(User u, int role);
}
