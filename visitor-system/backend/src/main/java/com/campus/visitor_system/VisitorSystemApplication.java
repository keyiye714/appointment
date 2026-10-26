package com.campus.visitor_system;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling
public class VisitorSystemApplication {

	public static void main(String[] args) {
		SpringApplication.run(VisitorSystemApplication.class, args);
	}

}