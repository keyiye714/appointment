package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Announcement;
import com.campus.visitor_system.entity.AnnouncementImage;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.AnnouncementImageRepository;
import com.campus.visitor_system.repository.AnnouncementRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Base64;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 校园公告：管理员发帖子（可带一张图），所有角色在首页和详情页看到 */
@RestController
@RequestMapping("/api/announcements")
public class AnnouncementController {

    @Autowired
    private AnnouncementRepository repository;

    @Autowired
    private AnnouncementImageRepository imageRepository;

    /** 最新的排最前面 */
    @GetMapping
    @RequireRole({})
    public List<Announcement> list() {
        return repository.findAllByOrderByCreatedAtDesc();
    }

    /** 详情。列表里已经有全部字段了，这个接口是按 id 直取，方便详情页刷新 */
    @GetMapping("/{id}")
    @RequireRole({})
    public ResponseEntity<Announcement> detail(@PathVariable Long id) {
        return repository.findById(id)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @PostMapping
    @RequireRole("ADMIN")
    public Map<String, Object> create(@RequestBody Announcement body, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        String title = body.getTitle() == null ? "" : body.getTitle().trim();
        if (title.isEmpty()) {
            response.put("status", "fail");
            response.put("message", "公告标题不能为空");
            return response;
        }
        Announcement a = new Announcement();
        a.setTitle(title);
        a.setContent(body.getContent() == null ? "" : body.getContent().trim());
        a.setImageId(body.getImageId());
        a.setAuthor(((User) request.getAttribute("currentUser")).getUsername());
        repository.save(a);
        response.put("status", "success");
        response.put("message", "公告已发布");
        return response;
    }

    /**
     * 上传配图：客户端把图片读成 base64 一起传过来。
     * 直接用 JSON 而不是 multipart，省得再配一遍上传解析。
     */
    @PostMapping("/upload")
    @RequireRole("ADMIN")
    public Map<String, Object> upload(@RequestBody Map<String, String> body) {
        Map<String, Object> response = new HashMap<>();
        String data = body.get("data");
        if (data == null || data.isEmpty()) {
            response.put("status", "fail");
            response.put("message", "图片为空");
            return response;
        }
        try {
            AnnouncementImage img = new AnnouncementImage();
            img.setContentType(body.getOrDefault("contentType", "image/jpeg"));
            img.setData(Base64.getDecoder().decode(data));
            imageRepository.save(img);
            response.put("status", "success");
            response.put("id", img.getId());
            return response;
        } catch (IllegalArgumentException e) {
            response.put("status", "fail");
            response.put("message", "图片数据不合法");
            return response;
        }
    }

    /** 配图二进制。客户端带 token 下载后转 data URL 再交给 Image 组件 */
    @GetMapping("/image/{id}")
    @RequireRole({})
    public ResponseEntity<byte[]> image(@PathVariable Long id) {
        AnnouncementImage img = imageRepository.findById(id).orElse(null);
        if (img == null || img.getData() == null) {
            return ResponseEntity.notFound().build();
        }
        MediaType type;
        try {
            type = MediaType.parseMediaType(img.getContentType());
        } catch (Exception e) {
            type = MediaType.IMAGE_JPEG;
        }
        return ResponseEntity.ok().contentType(type).body(img.getData());
    }

    @DeleteMapping("/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> delete(@PathVariable Long id) {
        Map<String, Object> response = new HashMap<>();
        repository.deleteById(id);
        response.put("status", "success");
        response.put("message", "公告已删除");
        return response;
    }
}
