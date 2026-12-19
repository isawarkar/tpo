/* 
 *  Class Name : This  
 *  v1.0 
 *  This file is copyrighted by Uddanda Technologies.  
 *  Contents of this file can not be changed with out the permission Uddanda Technologies 
 *  
 */
package tpo.hibernate.annotation;

import java.io.Serializable;
import java.util.Date;

import javax.persistence.Column;
import javax.persistence.Entity;
import javax.persistence.FetchType;
import javax.persistence.Id;
import javax.persistence.JoinColumn;
import javax.persistence.ManyToOne;
import javax.persistence.Table;

/**
 * @author Uddanda Technologies
 */
@Entity
@Table(name = "college")
public class College implements Serializable {

	// Fields

	/**
	 * 
	 */
	private static final long serialVersionUID = 1L;

	@Id
	@Column(name = "CollegeName", length = 20)
	private String collegeName;

	@Column(name = "collegeFullName", length = 200, nullable = false)
	private String collegeFullName;

	@Column(name = "place", length = 100, nullable = false)
	private String place;

	@Column(name = "university", length = 100, nullable = false)
	private String university;

	@Column(name = "dateOfOpening", nullable = false)
	private Date dateOfOpening;

	@Column(name = "emailAddress", length = 100, nullable = false)
	private String emailAddress;

	@Column(name = "siteAddress", length = 100)
	private String siteAddress;

	@Column(name = "address", length = 500, nullable = false)
	private String address;

	@ManyToOne(fetch = FetchType.LAZY)
	@JoinColumn(name = "userName")
	private Logindetails logindetails;

	// Constructors

	/** default constructor */
	public College() {
	}

	/** minimal constructor */
	public College(String collegeName, String place, String University,
			Date dateOfOpening, String emailAddress, String address) {
		this.collegeName = collegeName;
		this.place = place;
		this.university = University;
		this.dateOfOpening = dateOfOpening;
		this.emailAddress = emailAddress;
		this.address = address;
	}

	/** full constructor */
	public College(String collegeName, String place, String University,
			Date dateOfOpening, String emailAddress, String siteAddress,
			String address) {
		this.collegeName = collegeName;
		this.place = place;
		this.university = University;
		this.dateOfOpening = dateOfOpening;
		this.emailAddress = emailAddress;
		this.siteAddress = siteAddress;
		this.address = address;
	}

	// Property accessors

	public String getCollegeName() {
		return this.collegeName;
	}

	public void setCollegeName(String collegeName) {
		this.collegeName = collegeName;
	}

	public String getPlace() {
		return this.place;
	}

	public void setPlace(String place) {
		this.place = place;
	}

	public String getUniversity() {
		return this.university;
	}

	public void setUniversity(String university) {
		this.university = university;
	}

	public Date getDateOfOpening() {
		return this.dateOfOpening;
	}

	public void setDateOfOpening(Date dateOfOpening) {
		this.dateOfOpening = dateOfOpening;
	}

	public String getEmailAddress() {
		return this.emailAddress;
	}

	public void setEmailAddress(String emailAddress) {
		this.emailAddress = emailAddress;
	}

	public String getSiteAddress() {
		return this.siteAddress;
	}

	public void setSiteAddress(String siteAddress) {
		this.siteAddress = siteAddress;
	}

	public String getAddress() {
		return this.address;
	}

	public void setAddress(String address) {
		this.address = address;
	}

	public Logindetails getLogindetails() {
		return logindetails;
	}

	public void setLogindetails(Logindetails logindetails) {
		this.logindetails = logindetails;
	}

	public String getCollegeFullName() {
		return collegeFullName;
	}

	public void setCollegeFullName(String collegeFullName) {
		this.collegeFullName = collegeFullName;
	}

	@Override
	public int hashCode() {
		final int prime = 31;
		int result = 1;
		result = prime * result
				+ ((collegeName == null) ? 0 : collegeName.hashCode());
		result = prime * result
				+ ((dateOfOpening == null) ? 0 : dateOfOpening.hashCode());
		return result;
	}

	@Override
	public boolean equals(Object obj) {
		if (this == obj)
			return true;
		if (obj == null)
			return false;
		if (getClass() != obj.getClass())
			return false;
		College other = (College) obj;
		if (collegeName == null) {
			if (other.collegeName != null)
				return false;
		} else if (!collegeName.equals(other.collegeName))
			return false;
		if (dateOfOpening == null) {
			if (other.dateOfOpening != null)
				return false;
		} else if (!dateOfOpening.equals(other.dateOfOpening))
			return false;
		return true;
	}

}