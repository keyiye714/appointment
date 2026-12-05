package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Announcement;
import com.campus.visitor_system.entity.AnnouncementImage;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.AnnouncementImageRepository;
import com.campus.visitor_system.repository.AnnouncementRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.Base64;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Stream;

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

    /**
     * 项目文件夹里的候选配图。模拟器 App 看不到电脑文件系统，
     * 就由后端代读本机文件夹——把图片丢进这个目录，App 里直接选。
     * <p>
     * 路径不写死（原来写的是 D:\appointment\...，换电脑/换目录就废了）：
     * 先看启动参数 app.announcement-images-dir，没给就按下面的顺序向上找
     * 已经存在的 announcement_images 目录，找不到再退回到「工作目录/../../」新建。
     * 这样项目整体换盘、换父目录都不用改代码。
     */
    @Value("${app.announcement-images-dir:}")
    private String imageDirConfig;

    private static final String IMAGE_DIR_NAME = "announcement_images";
    private static final Set<String> IMAGE_SUFFIXES = Set.of(".jpg", ".jpeg", ".png", ".webp");

    /** 解析出配图目录的绝对路径 */
    private Path localImageDir() {
        // 1) 显式配置优先
        if (imageDirConfig != null && !imageDirConfig.isBlank()) {
            Path p = Paths.get(imageDirConfig.trim());
            if (!p.isAbsolute()) {
                p = Paths.get(System.getProperty("user.dir")).resolve(p);
            }
            return p.normalize().toAbsolutePath();
        }
        // 2) 从工作目录逐级向上找现成的目录（backend → 项目根，最多找 4 层）
        Path cur = Paths.get(System.getProperty("user.dir")).toAbsolutePath().normalize();
        Path fallback = null;
        for (int i = 0; i < 4 && cur != null; i++) {
            Path candidate = cur.resolve(IMAGE_DIR_NAME);
            if (fallback == null) {
                fallback = candidate;
            }
            if (Files.isDirectory(candidate)) {
                return candidate;
            }
            cur = cur.getParent();
        }
        // 3) 都没有就落到最高一层的候选（会被 localImages 自动创建）
        return fallback;
    }

    /** 列出项目文件夹里可用的图片文件名 */
    @GetMapping("/local-images")
    @RequireRole("ADMIN")
    public Map<String, Object> localImages() {
        Map<String, Object> response = new HashMap<>();
        Path dir = localImageDir();
        try {
            if (!Files.isDirectory(dir)) {
                Files.createDirectories(dir);
            }
            List<String> names;
            try (Stream<Path> files = Files.list(dir)) {
                names = files
                        .filter(Files::isRegularFile)
                        .map(p -> p.getFileName().toString())
                        .filter(n -> {
                            int dot = n.lastIndexOf('.');
                            return dot >= 0 && IMAGE_SUFFIXES.contains(n.substring(dot).toLowerCase());
                        })
                        .sorted()
                        .toList();
            }
            response.put("status", "success");
            response.put("images", names);
            response.put("dir", dir.toString());
            return response;
        } catch (IOException e) {
            response.put("status", "fail");
            response.put("message", "读取项目文件夹失败：" + e.getMessage());
            response.put("dir", dir.toString());
            return response;
        }
    }

    /** 把项目文件夹里选中的图片导入成公告配图，返回 imageId */
    @PostMapping("/local-images/import")
    @RequireRole("ADMIN")
    public Map<String, Object> importLocalImage(@RequestBody Map<String, String> body) {
        Map<String, Object> response = new HashMap<>();
        String name = body.get("name");
        if (name == null || name.isBlank()
                || name.contains("/") || name.contains("\\") || name.contains("..")) {
            response.put("status", "fail");
            response.put("message", "文件名不合法");
            return response;
        }
        Path dir = localImageDir();
        Path file = dir.resolve(name).normalize();
        if (!file.startsWith(dir) || !Files.isRegularFile(file)) {
            response.put("status", "fail");
            response.put("message", "图片不存在");
            return response;
        }
        int dot = name.lastIndexOf('.');
        String type = dot < 0 ? "image/jpeg"
                : switch (name.substring(dot).toLowerCase()) {
                    case ".png" -> "image/png";
                    case ".webp" -> "image/webp";
                    default -> "image/jpeg";
                };
        try {
            AnnouncementImage img = new AnnouncementImage();
            img.setContentType(type);
            img.setData(Files.readAllBytes(file));
            imageRepository.save(img);
            response.put("status", "success");
            response.put("id", img.getId());
            return response;
        } catch (IOException e) {
            response.put("status", "fail");
            response.put("message", "读取图片失败：" + e.getMessage());
            return response;
        }
    }

    /** 配图二进制。客户端带 token 下载后转 data URL 再交给 Image 组件 */
    @GetMapping("/image/{id}")
    @RequireRole({})
    public ResponseEntity<byte[]> image(@PathVariable Long id) {        AnnouncementImage img = imageRepository.findById(id).orElse(null);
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
