package cn.sift.controller;

import cn.sift.service.ExchangeService;
import java.io.IOException;
import java.util.List;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/v1")
public class ExchangeController {
  private final ExchangeService service;

  public ExchangeController(ExchangeService service) {
    this.service = service;
  }

  @GetMapping("/students/import")
  public ResponseEntity<byte[]> students() throws IOException {
    return service.students();
  }

  @GetMapping("/problems/import")
  public ResponseEntity<byte[]> template() throws IOException {
    return service.template();
  }

  @PostMapping({"/students/import", "/problems/import"})
  public Object upload(@RequestParam MultipartFile file) {
    return service.upload(file);
  }

  @GetMapping("/problems/export")
  public ResponseEntity<byte[]> export(
      @RequestParam List<Integer> ids, @RequestParam(defaultValue = "false") boolean includeCases)
      throws IOException {
    return service.export(ids, includeCases);
  }

  @GetMapping("/contests/{cid}/export")
  public ResponseEntity<byte[]> ranking(
      @PathVariable int cid, @RequestParam(defaultValue = "xlsx") String format)
      throws IOException {
    return service.ranking(cid, format);
  }
}
