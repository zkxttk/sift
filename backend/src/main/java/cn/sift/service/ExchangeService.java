package cn.sift.service;

import java.io.IOException;
import java.util.List;
import org.springframework.http.ResponseEntity;
import org.springframework.web.multipart.MultipartFile;

public interface ExchangeService {
  ResponseEntity<byte[]> students() throws IOException;

  ResponseEntity<byte[]> template() throws IOException;

  Object upload(MultipartFile file);

  ResponseEntity<byte[]> export(List<Integer> ids, boolean includeCases) throws IOException;

  ResponseEntity<byte[]> ranking(int cid, String format) throws IOException;
}
