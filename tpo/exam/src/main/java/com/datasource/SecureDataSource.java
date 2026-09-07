package com.datasource;

import org.springframework.jdbc.datasource.DriverManagerDataSource;


public class SecureDataSource extends DriverManagerDataSource {

	 @Override 
     public String getPassword() { 
             String password = super.getPassword(); 
             return password; 
     } 
	 
	@Override
	public String getUsername() {
		 String userName = super.getUsername();
         return userName; 
	}
	
	@Override
	public String getUrl() {
		 String url = super.getUrl();
		 String decUrl = url + "?UseUnicode=true&characterEncoding=utf8";
		 return decUrl; 
	}
	
}
