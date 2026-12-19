/**
 * 
 */
package tpo.beans;

import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Set;

import javax.faces.component.UIComponent;
import javax.faces.component.UISelectItems;
import javax.faces.component.html.HtmlSelectOneMenu;
import javax.faces.event.ValueChangeEvent;
import javax.faces.model.SelectItem;
import javax.persistence.criteria.CriteriaBuilder;
import javax.persistence.criteria.CriteriaQuery;
import javax.persistence.criteria.Join;
import javax.persistence.criteria.Root;

import org.hibernate.HibernateException;
import org.hibernate.Session;
import org.hibernate.SessionFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Scope;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import tpo.admin.beans.AdminUser;
import tpo.hibernate.annotation.EmployeeEfforts;
import tpo.hibernate.annotation.Logindetails;
import tpo.hibernate.annotation.Module;
import tpo.hibernate.annotation.Project;
import tpo.util.CCPConstant;
import tpo.util.FbMessageUtil;

/**
 * @author indrajeet
 * 
 */
@Repository("AddEffort")
@Transactional(readOnly = true)
@Scope("session")
public class AddEffort {

	private HtmlSelectOneMenu module;

	private Session session = null;

	private HtmlSelectOneMenu projectsListSelectOne = new HtmlSelectOneMenu();

	private EmployeeEfforts employeeEffort;

	private String currentDocMode = CCPConstant.CREATE;

	@Autowired
	private SessionFactory sessionFactory;

	@Transactional(readOnly = false, propagation = Propagation.REQUIRES_NEW)
	public void save() {
		boolean isRecordExist = false;
		try {
			session = sessionFactory.getCurrentSession();
			CriteriaBuilder cb = session.getCriteriaBuilder();
			CriteriaQuery<Logindetails> cq = cb.createQuery(Logindetails.class);
			Root<Logindetails> root = cq.from(Logindetails.class);
			String userName = AdminUser.getUser().getUserName();
			if (AdminUser.getUser().getChildUserName() != null && !AdminUser.getUser().getChildUserName().isEmpty()) {
				userName = AdminUser.getUser().getChildUserName();
			}
			cq.where(cb.equal(root.get("userName"), userName));
			Logindetails logindetails = session.createQuery(cq).getResultStream().findFirst().orElse(null);
			if (CCPConstant.CREATE.equalsIgnoreCase(currentDocMode)) {
				employeeEffort.setEffortid(null);
				isRecordExist = isEffortExist(employeeEffort.getSdate());
				employeeEffort.setLogindetails(logindetails);
				employeeEffort.setCreatedBy(AdminUser.getUser().getParent());
			}
			employeeEffort.setStatus(CCPConstant.EFFORT_SUBMMITED);
			if (!isRecordExist) {

				session.saveOrUpdate(employeeEffort);
				UIBackingBean.setSuccessMessage(FbMessageUtil.getLabel("Your_effort_was_successfully", currentDocMode));
			} else {
				UIBackingBean.setSuccessMessage(
						FbMessageUtil.getLabel("Effort_is_all_ready_exists_for", employeeEffort.getSdate()));
			}
		} catch (HibernateException e) {

			e.printStackTrace();
		}
	}

	private boolean isEffortExist(Date date) {
		// NOTE: assumes effortid's Java type is Long; change CriteriaQuery<Long> below
		// to match the actual type of EmployeeEfforts.getEffortid() if different.
		CriteriaBuilder cb = session.getCriteriaBuilder();
		CriteriaQuery<Long> cq = cb.createQuery(Long.class);
		Root<EmployeeEfforts> root = cq.from(EmployeeEfforts.class);
		Join<Object, Object> logindetails = root.join("logindetails");
		cq.select(root.get("effortid"));
		cq.where(
				cb.equal(logindetails.get("userName"), AdminUser.getUser().getUserName()),
				cb.equal(root.get("sdate"), date));
		if (session.createQuery(cq).getResultStream().findFirst().orElse(null) != null) {
			return true;
		}
		return false;
	}

	public void initEffort(EmployeeEfforts employeeEfforts) {
		if (employeeEfforts != null) {
			this.employeeEffort = employeeEfforts;
			session = sessionFactory.getCurrentSession();
			module = new HtmlSelectOneMenu();
			loadModules(employeeEffort.getProject());
			currentDocMode = CCPConstant.UPDATE;
		}
	}

	@SuppressWarnings("unchecked")
	public void renderModule(ValueChangeEvent event) {
		session = sessionFactory.getCurrentSession();
		if (projectsListSelectOne.getValue() != null && !projectsListSelectOne.getValue().toString().isEmpty()) {
			loadModules(Long.valueOf(projectsListSelectOne.getValue().toString()));
		}
	}

	private void loadModules(Long projectId) {
		Project project1 = (Project) session.get(Project.class, projectId);
		if (project1 != null) {
			Set<Module> moduleSet = project1.getModules();
			UISelectItems selectItems = new UISelectItems();
			List<SelectItem> items = new ArrayList<SelectItem>();
			items.add(new SelectItem("", ""));
			for (Module module : moduleSet) {
				if (module.getStatus() == 1L) {
					items.add(new SelectItem(module.getModuleid(), module.getModulename()));
				}
			}
			selectItems.setValue(items);
			List<UIComponent> listOfUIComponents = module.getChildren();
			listOfUIComponents.clear();
			listOfUIComponents.add(selectItems);
		}
	}

	public HtmlSelectOneMenu getModule() {
		return module;
	}

	public void setModule(HtmlSelectOneMenu module) {
		this.module = module;
	}

	public Session getSession() {
		return session;
	}

	public void setSession(Session session) {
		this.session = session;
	}

	public HtmlSelectOneMenu getProjectsListSelectOne() {
		if (projectsListSelectOne != null) {
			session = sessionFactory.getCurrentSession();
			CriteriaBuilder cb = session.getCriteriaBuilder();
			CriteriaQuery<Project> cq = cb.createQuery(Project.class);
			Root<Project> root = cq.from(Project.class);
			List<String> users = new ArrayList<String>();
			users.addAll(AdminUser.getUser().getUserList());
			users.add(AdminUser.getUser().getParent());

			cq.where(root.get("createdBy").in(users));
			List<Project> projectsList = session.createQuery(cq).getResultList();
			UISelectItems selectItems = new UISelectItems();
			List<SelectItem> items = new ArrayList<SelectItem>();
			items.add(new SelectItem("", ""));
			for (Project project : projectsList) {
				if (project.getStatus() == 1L) {
					items.add(new SelectItem(project.getProjectid(), project.getProjectname()));
				}
			}
			selectItems.setValue(items);
			List<UIComponent> listOfUIComponents = projectsListSelectOne.getChildren();
			listOfUIComponents.clear();
			listOfUIComponents.add(selectItems);
		}
		return projectsListSelectOne;
	}

	public void setProjectsListSelectOne(HtmlSelectOneMenu projectsListSelectOne) {
		this.projectsListSelectOne = projectsListSelectOne;
	}

	public EmployeeEfforts getEmployeeEffort() {
		return employeeEffort;
	}

	public void setEmployeeEffort(EmployeeEfforts employeeEffort) {
		this.employeeEffort = employeeEffort;
	}

	public String getCurrentDocMode() {
		return currentDocMode;
	}

	public void setCurrentDocMode(String currentDocMode) {
		this.currentDocMode = currentDocMode;
	}

}
