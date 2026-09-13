package tpo.beans;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.Serializable;
import java.math.BigInteger;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

import javax.faces.context.FacesContext;
import javax.persistence.criteria.CriteriaBuilder;
import javax.persistence.criteria.CriteriaQuery;
import javax.persistence.criteria.Predicate;
import javax.persistence.criteria.Root;
import javax.servlet.http.HttpServletResponse;

import org.hibernate.HibernateException;
import org.hibernate.Session;
import org.hibernate.SessionFactory;
import org.hibernate.query.NativeQuery;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Scope;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import tpo.hibernate.annotation.DocumentList;
import tpo.util.FbMessageUtil;
import tpo.util.ResourceID;
import tpo.util.TpoUtil;

@Component("AllDocumentsBean")
@Scope("session")
public class AllDocumentsBean implements Serializable {

	private Logger logger = LoggerFactory.getLogger(AllDocumentsBean.class);

	private List<DocumentList> allDocumentList = new ArrayList<DocumentList>();
	private List<DocumentList> selectedDocumentList = new ArrayList<DocumentList>();

	private String documentName;

	@Autowired
	private SessionFactory sessionFactory;

	@Autowired
	private Pagination pagination;

	/**
	 * 
	 */
	private static final long serialVersionUID = 1L;

	public String getDocumentName() {
		return documentName;
	}

	public void setDocumentName(String documentName) {
		this.documentName = documentName;
	}

	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public boolean isDocAvailable(String docName) {
		boolean flag = false;
		StudentRegistrationBean bean = (StudentRegistrationBean) TpoUtil
				.getManagedBean(StudentRegistrationBean.class.getSimpleName());
		Session session = sessionFactory.getCurrentSession();
		if (bean != null && session != null) {
			CriteriaBuilder cb = session.getCriteriaBuilder();
			CriteriaQuery<DocumentList> cq = cb.createQuery(DocumentList.class);
			Root<DocumentList> root = cq.from(DocumentList.class);
			cq.where(
					cb.equal(root.get("documentID").get("rollnumber"), bean.getRegistration().getRollnumber()),
					cb.equal(root.get("documentID").get("documentName"), docName));
			DocumentList documentList = session.createQuery(cq).getResultStream().findFirst().orElse(null);
			if (documentList != null) {
				flag = true;
			}
		}
		return flag;
	}


	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public byte[] getImageBytesAsImage(DocumentList documentList) {
		ByteArrayOutputStream arrayOutputStream = new ByteArrayOutputStream();
		InputStream stream = null;
		try {
			if (documentList != null) {
				stream = documentList.getDocument().getBinaryStream();
				byte[] buf = new byte[100000];

				int bytesRead;
				do {
					bytesRead = stream.read(buf);
					if (bytesRead != -1)
						arrayOutputStream.write(buf, 0, bytesRead);
				} while (bytesRead != -1);
				arrayOutputStream.close();
			}

		} catch (IOException e) {
			throw new RuntimeException(e);
		} catch (SQLException e) {
			
			e.printStackTrace();
		}
		return arrayOutputStream.toByteArray();
	}

	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public void downloadResume() {
		if (selectedDocumentList != null && selectedDocumentList.size() == 0) {
			UIBackingBean.setInfoMessage(FbMessageUtil.getLabel(ResourceID.Error4));
		} else {
			OutputStream servletOutputStream = null;
			HttpServletResponse response = null;
			FacesContext facesContext = null;
			try {
				DocumentList  docObject = selectedDocumentList.get(0);
				if (docObject != null) {
					facesContext = FacesContext.getCurrentInstance();
					response = (HttpServletResponse) facesContext.getExternalContext().getResponse();
					servletOutputStream = response.getOutputStream();
					response.setContentType("application/jpeg");
					response.setHeader("Content-Disposition", "attachment; filename=" + docObject.getDocumentID().getDocumentName() + ".jpeg");
					servletOutputStream.write(getImageBytesAsImage(docObject));
				}
			} catch (IOException e) {
			} finally {
				try {
					if (servletOutputStream != null) {
						servletOutputStream.close();
						facesContext.responseComplete();
					}
				} catch (IOException e) {
				}
			}
		}
	}

	public void searchRecord() {
		Pagination pagination = Pagination.getPagination();
		pagination.resetCurrentPage();
	}

	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public void inIt() {
		try {
			StudentRegistrationBean bean = (StudentRegistrationBean) TpoUtil
					.getManagedBean(StudentRegistrationBean.class.getSimpleName());
			Session session = sessionFactory.getCurrentSession();
			if (bean != null && session != null) {
				CriteriaBuilder cb = session.getCriteriaBuilder();
				CriteriaQuery<DocumentList> cq = cb.createQuery(DocumentList.class);
				Root<DocumentList> root = cq.from(DocumentList.class);
				List<Predicate> predicates = new ArrayList<Predicate>();
				predicates.add(cb.equal(root.get("documentID").get("rollnumber"), bean.getRegistration().getRollnumber()));
				String sqlStr = "select count(documentName) from documentlist where rollnumber='"
						+ bean.getRegistration().getRollnumber() + "'";

				if (documentName != null && !documentName.equals("")) {
					predicates.add(cb.like(cb.lower(root.get("documentID").get("documentName")), "%" + documentName.toLowerCase() + "%"));
					sqlStr = sqlStr + " and documentName like '%" + documentName + "%'";
				}
				cq.where(predicates.toArray(new Predicate[0]));
				NativeQuery<?> query = session.createSQLQuery(sqlStr);
				BigInteger totalCount = (BigInteger) query.uniqueResult();
				pagination.setTotalDisplayRecords(totalCount.intValue());
				allDocumentList = session.createQuery(cq)
						.setFirstResult(pagination.getPageSize() * (pagination.getCurrentPage() - 1))
						.setMaxResults(pagination.getPageSize())
						.getResultList();
			}
		} catch (HibernateException e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		} catch (Exception e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		}
	}

	public List<DocumentList> getAllDocumentList() {
		return allDocumentList;
	}

	public void setAllDocumentList(List<DocumentList> allDocumentList) {
		this.allDocumentList = allDocumentList;
	}

	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public void deleteSeletedRecord() {
		try {
			if (selectedDocumentList != null && selectedDocumentList.size() == 0) {
				UIBackingBean.setInfoMessage(FbMessageUtil.getLabel(ResourceID.Error4));
			} else {
				Session session = sessionFactory.getCurrentSession();
				for (DocumentList documentList : selectedDocumentList) {
					session.delete(documentList);
				}
				UIBackingBean.setSuccessMessage(FbMessageUtil.getLabel(ResourceID.Success1));
			}
		} catch (HibernateException e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		} catch (Exception e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		}
	}
	
	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public void verifySelected() {
		try {
			if (selectedDocumentList != null && selectedDocumentList.size() == 0) {
				UIBackingBean.setInfoMessage(FbMessageUtil.getLabel(ResourceID.Error4));
			} else {
				Session session = sessionFactory.getCurrentSession();
				for (DocumentList documentList : selectedDocumentList) {
					documentList.setIsVerifiedWithOrgnal(true);
					documentList.setVerifiedDate(Calendar.getInstance().getTime());
					session.update(documentList);
				}
				UIBackingBean.setSuccessMessage(FbMessageUtil.getLabel(ResourceID.Success1));
			}
		} catch (HibernateException e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		} catch (Exception e) {
			logger.error(e.getMessage());
			e.printStackTrace();
		}
	}

	public List<DocumentList> getSelectedDocumentList() {
		return selectedDocumentList;
	}

	public void setSelectedDocumentList(List<DocumentList> selectedDocumentList) {
		this.selectedDocumentList = selectedDocumentList;
	}

}