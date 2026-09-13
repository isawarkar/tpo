/* 
 *  Class Name : This  
 *  v1.0 
 *  This file is copyrighted by Uddanda Technologies.  
 *  Contents of this file can not be changed with out the permission Uddanda Technologies 
 *  
 */
package tpo.beans;

import java.util.Date;
import java.util.List;

import javax.persistence.criteria.CriteriaBuilder;
import javax.persistence.criteria.CriteriaQuery;
import javax.persistence.criteria.Root;

import org.hibernate.HibernateException;
import org.hibernate.Session;
import org.hibernate.SessionFactory;
import org.openfaces.event.AjaxActionEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Scope;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import tpo.admin.beans.AdminUser;
import tpo.hibernate.annotation.StudentFeeDetails;
import tpo.util.CCPConstant;
import tpo.util.FbMessageUtil;
import tpo.util.TpoUtil;

/**
 * @author Uddanda Technologies
 */
@Repository("StudentFeeBean")
@Transactional(readOnly = true)
@Scope("session")
public class StudentFeeBean {

	private Logger logger = LoggerFactory.getLogger(StudentFeeBean.class);

	private StudentFeeDetails studentFeeDetails;

	private String currentDocMode = CCPConstant.CREATE;

	@Autowired
	private SessionFactory sessionFactory;

	public void initFee(StudentFeeDetails studentFeeDetails) {
		this.studentFeeDetails = studentFeeDetails;
		currentDocMode = CCPConstant.UPDATE;
	}

	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public void addFeeDetails() {
		try {
			if((studentFeeDetails.getRollNumber()== null || "".equals(studentFeeDetails.getRollNumber())) 
					||(studentFeeDetails.getAmountPaid()== null || "".equals(studentFeeDetails.getAmountPaid()))
					||(studentFeeDetails.getPaidOn()== null || "".equals(studentFeeDetails.getPaidOn()))
					||(studentFeeDetails.getAmountDue()== null || "".equals(studentFeeDetails.getAmountDue()))
					||(studentFeeDetails.getDueOn()== null || "".equals(studentFeeDetails.getDueOn()))){
				UIBackingBean.setErrorMessage(FbMessageUtil.getLabel("Please_enter_all_the_mandatory_fields_in","Form"));
				return;
			}
			Session session = sessionFactory.getCurrentSession();
			FeeTableBean bean = (FeeTableBean) TpoUtil.getManagedBean(FeeTableBean.class.getSimpleName());
			if (bean != null) {
				bean.setShowWarnig(false);
			}
			AdminUser user = AdminUser.getUser();
			if (user != null) {
				studentFeeDetails.setCreatedBy(user.getUserName());
			}
			if (studentFeeDetails.getDueOn().after(new Date())) {
				studentFeeDetails.setReminderOn(true);
			}
			if (CCPConstant.CREATE.equals(currentDocMode)) {
				CriteriaBuilder cb = session.getCriteriaBuilder();
				CriteriaQuery<StudentFeeDetails> cq = cb.createQuery(StudentFeeDetails.class);
				Root<StudentFeeDetails> root = cq.from(StudentFeeDetails.class);
				cq.where(
						cb.like(cb.lower(root.get("rollNumber")), "%" + studentFeeDetails.getRollNumber().toLowerCase() + "%"),
						cb.isNotNull(root.get("amountDue")));
				List<StudentFeeDetails> list = session.createQuery(cq).getResultList();
				for (StudentFeeDetails detail : list) {
					detail.setAmountDue(null);
					detail.setDueOn(null);
					detail.setReminderOn(false);
					session.update(detail);
				}
				session.save(studentFeeDetails);
				currentDocMode = CCPConstant.UPDATE;
				UIBackingBean.setSuccessMessage(FbMessageUtil.getLabel("feedetailsAddedSuccessfully"));
			} else {
				session.update(studentFeeDetails);
				UIBackingBean.setSuccessMessage(FbMessageUtil.getLabel("feedetailsUpdatedSuccessfully"));
			}

		} catch (HibernateException e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		} catch (NumberFormatException e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		} catch (Exception e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		}
	}

	public StudentFeeDetails getStudentFeeDetails() {
		return studentFeeDetails;
	}

	public void setStudentFeeDetails(StudentFeeDetails studentFeeDetails) {
		this.studentFeeDetails = studentFeeDetails;
	}

	public String getCurrentDocMode() {
		return currentDocMode;
	}

	public void setCurrentDocMode(String currentDocMode) {
		this.currentDocMode = currentDocMode;
	}

	public void calculateDueAmount(AjaxActionEvent actionEvent) {
		if (CCPConstant.CREATE.equals(currentDocMode)) {
			Session session = sessionFactory.getCurrentSession();
			CriteriaBuilder cb = session.getCriteriaBuilder();
			CriteriaQuery<StudentFeeDetails> cq = cb.createQuery(StudentFeeDetails.class);
			Root<StudentFeeDetails> root = cq.from(StudentFeeDetails.class);
			cq.where(cb.equal(root.get("rollNumber"), studentFeeDetails.getRollNumber()));
			// cq.where(cb.and(cq.getRestriction(), cb.notEqual(root.get("dueOn"), null)));
			List<StudentFeeDetails> details = session.createQuery(cq).getResultList();
			if (details != null && !details.isEmpty()) {
				for (StudentFeeDetails feeDetail : details) {
					if (feeDetail.getDueOn() != null) {
						studentFeeDetails.setDueOn(feeDetail.getDueOn());
						studentFeeDetails.setAmountDue(feeDetail.getAmountDue() - studentFeeDetails.getAmountPaid());
						break;
					}
				}
			}
		}
	}
}
