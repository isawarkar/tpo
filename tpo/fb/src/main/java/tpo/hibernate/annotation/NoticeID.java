/* 
 *  Class Name : This  
 *  v1.0 
 *  This file is copyrighted by Uddanda Technologies.  
 *  Contents of this file can not be changed with out the permission Uddanda Technologies 
 *  
 */
package tpo.hibernate.annotation;

import java.io.Serializable;

/**
 * Composite key of {@link Notice} (noticeName + createdBy), used with
 * {@code @IdClass}. Field names must match the {@code @Id} fields in Notice.
 *
 * @author Uddanda Technologies
 */
public class NoticeID implements Serializable {

	private static final long serialVersionUID = 1L;

	private String noticeName;

	private String createdBy;

	public NoticeID() {

	}

	public NoticeID(String noticeName, String createdBy) {
		this.noticeName = noticeName;
		this.createdBy = createdBy;
	}

	public String getNoticeName() {
		return noticeName;
	}

	public void setNoticeName(String noticeName) {
		this.noticeName = noticeName;
	}

	public String getCreatedBy() {
		return createdBy;
	}

	public void setCreatedBy(String createdBy) {
		this.createdBy = createdBy;
	}

	@Override
	public int hashCode() {
		final int prime = 31;
		int result = 1;
		result = prime * result + ((createdBy == null) ? 0 : createdBy.hashCode());
		result = prime * result + ((noticeName == null) ? 0 : noticeName.hashCode());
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
		NoticeID other = (NoticeID) obj;
		if (createdBy == null) {
			if (other.createdBy != null)
				return false;
		} else if (!createdBy.equals(other.createdBy))
			return false;
		if (noticeName == null) {
			if (other.noticeName != null)
				return false;
		} else if (!noticeName.equals(other.noticeName))
			return false;
		return true;
	}

}
