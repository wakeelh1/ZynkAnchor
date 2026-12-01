let currentUser = null;
let currentClassroom = null;
let currentPage = 'classrooms';

function init() {
  const token = localStorage.getItem('token');
  const userStr = localStorage.getItem('user');
  
  if (token && userStr) {
    try {
      currentUser = JSON.parse(userStr);
      api.token = token;
      showApp();
    } catch (e) {
      showAuth();
    }
  } else {
    showAuth();
  }
}

function showAuth() {
  document.getElementById('auth-container').style.display = 'flex';
  document.getElementById('app-container').style.display = 'none';
}

function showApp() {
  document.getElementById('auth-container').style.display = 'none';
  document.getElementById('app-container').style.display = 'block';
  
  updateUserUI();
  loadPage('classrooms');
  loadNotificationCount();
}

function updateUserUI() {
  const avatar = document.getElementById('user-avatar');
  const userName = document.getElementById('user-name');
  
  if (currentUser) {
    avatar.textContent = currentUser.name.charAt(0).toUpperCase();
    userName.textContent = currentUser.name;
    
    if (currentUser.role === 'admin') {
      document.getElementById('admin-nav').style.display = 'block';
    } else {
      document.getElementById('admin-nav').style.display = 'none';
    }
    
    if (currentUser.theme === 'dark') {
      document.body.classList.add('dark-theme');
    } else {
      document.body.classList.remove('dark-theme');
    }
  }
}

async function loadNotificationCount() {
  try {
    const data = await api.getUnreadCount();
    const badge = document.getElementById('notification-badge');
    if (data.count > 0) {
      badge.textContent = data.count > 9 ? '9+' : data.count;
      badge.style.display = 'flex';
    } else {
      badge.style.display = 'none';
    }
  } catch (e) {
    console.error('Failed to load notifications:', e);
  }
}

function showLoginForm() {
  document.getElementById('login-form').style.display = 'block';
  document.getElementById('register-form').style.display = 'none';
}

function showRegisterForm() {
  document.getElementById('login-form').style.display = 'none';
  document.getElementById('register-form').style.display = 'block';
}

async function handleLogin(e) {
  e.preventDefault();
  const email = document.getElementById('login-email').value;
  const password = document.getElementById('login-password').value;
  
  try {
    const data = await api.login(email, password);
    currentUser = data.user;
    localStorage.setItem('user', JSON.stringify(data.user));
    showApp();
    showToast('Welcome back!', 'success');
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function handleRegister(e) {
  e.preventDefault();
  const name = document.getElementById('register-name').value;
  const email = document.getElementById('register-email').value;
  const password = document.getElementById('register-password').value;
  const role = document.getElementById('register-role').value;
  
  try {
    const data = await api.register(name, email, password, role);
    currentUser = data.user;
    localStorage.setItem('user', JSON.stringify(data.user));
    showApp();
    showToast('Registration successful!', 'success');
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function loadPage(page) {
  currentPage = page;
  
  document.querySelectorAll('.nav-link').forEach(link => {
    link.classList.remove('active');
    if (link.dataset.page === page) {
      link.classList.add('active');
    }
  });
  
  const content = document.getElementById('main-content');
  
  switch(page) {
    case 'classrooms':
      loadClassrooms();
      break;
    case 'notifications':
      loadNotifications();
      break;
    case 'settings':
      loadSettings();
      break;
    case 'admin':
      loadAdmin();
      break;
    default:
      loadClassrooms();
  }
}

async function loadClassrooms() {
  const content = document.getElementById('main-content');
  content.innerHTML = `
    <div class="page-header">
      <h1>My Classrooms</h1>
      <div style="display: flex; gap: 1rem;">
        <button class="btn btn-secondary" onclick="showJoinModal()">Join Classroom</button>
        ${currentUser.role !== 'student' ? '<button class="btn btn-primary" onclick="showCreateClassroomModal()">Create Classroom</button>' : ''}
      </div>
    </div>
    <div id="classrooms-grid" class="classroom-grid">
      <div class="empty-state">Loading...</div>
    </div>
  `;
  
  try {
    const data = await api.getClassrooms();
    const grid = document.getElementById('classrooms-grid');
    
    if (data.classrooms.length === 0) {
      grid.innerHTML = `
        <div class="empty-state">
          <h3>No classrooms yet</h3>
          <p>Join a classroom using a code or create one if you're a teacher.</p>
        </div>
      `;
    } else {
      grid.innerHTML = data.classrooms.map(classroom => `
        <div class="card classroom-card" onclick="openClassroom('${classroom.id}')">
          <h3>${classroom.title}</h3>
          <p>${classroom.description || 'No description'}</p>
          <div class="classroom-meta">
            <span>${classroom.member_count || 0} members</span>
            <span class="badge badge-primary">${classroom.code}</span>
          </div>
        </div>
      `).join('');
    }
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function openClassroom(id) {
  currentClassroom = id;
  
  const content = document.getElementById('main-content');
  content.innerHTML = '<div class="empty-state">Loading...</div>';
  
  try {
    const data = await api.getClassroom(id);
    const classroom = data.classroom;
    
    const isTeacher = currentUser.role !== 'student' || classroom.owner_id === currentUser.id;
    
    content.innerHTML = `
      <div class="page-header">
        <div>
          <button class="btn btn-secondary btn-sm" onclick="loadClassrooms()" style="margin-bottom: 1rem;">
            Back to Classrooms
          </button>
          <h1>${classroom.title}</h1>
          <p style="color: var(--gray);">${classroom.description || ''}</p>
        </div>
        <div>
          <span class="badge badge-primary" style="font-size: 1rem; padding: 0.5rem 1rem;">Code: ${classroom.code}</span>
        </div>
      </div>
      
      <div class="tabs">
        <div class="tab active" onclick="loadClassroomTab('announcements')">Announcements</div>
        <div class="tab" onclick="loadClassroomTab('assignments')">Assignments</div>
        <div class="tab" onclick="loadClassroomTab('meetings')">Meetings</div>
        <div class="tab" onclick="loadClassroomTab('members')">Members</div>
        ${isTeacher ? '<div class="tab" onclick="loadClassroomTab(\'analytics\')">Analytics</div>' : ''}
      </div>
      
      <div id="classroom-content"></div>
    `;
    
    loadClassroomTab('announcements');
  } catch (error) {
    showToast(error.message, 'error');
    loadClassrooms();
  }
}

async function loadClassroomTab(tab) {
  document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
  event.target.classList.add('active');
  
  const content = document.getElementById('classroom-content');
  
  switch(tab) {
    case 'announcements':
      await loadAnnouncements();
      break;
    case 'assignments':
      await loadAssignments();
      break;
    case 'meetings':
      await loadMeetings();
      break;
    case 'members':
      await loadMembers();
      break;
    case 'analytics':
      await loadClassroomAnalytics();
      break;
  }
}

async function loadAnnouncements() {
  const content = document.getElementById('classroom-content');
  const isTeacher = currentUser.role !== 'student';
  
  try {
    const data = await api.getAnnouncements(currentClassroom);
    
    content.innerHTML = `
      ${isTeacher ? '<button class="btn btn-primary" onclick="showAnnouncementModal()" style="margin-bottom: 1rem;">Post Announcement</button>' : ''}
      <div class="card">
        ${data.announcements.length === 0 ? '<div class="empty-state">No announcements yet</div>' :
          data.announcements.map(a => `
            <div class="list-item">
              <div class="list-item-content">
                <h4>${a.title}</h4>
                <p>${a.body || ''}</p>
                <small style="color: var(--gray);">Posted by ${a.creator_name} on ${new Date(a.created_at).toLocaleDateString()}</small>
              </div>
            </div>
          `).join('')
        }
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadAssignments() {
  const content = document.getElementById('classroom-content');
  const isTeacher = currentUser.role !== 'student';
  
  try {
    const data = await api.getAssignments(currentClassroom);
    
    content.innerHTML = `
      ${isTeacher ? '<button class="btn btn-primary" onclick="showAssignmentModal()" style="margin-bottom: 1rem;">Create Assignment</button>' : ''}
      <div class="card">
        ${data.assignments.length === 0 ? '<div class="empty-state">No assignments yet</div>' :
          data.assignments.map(a => `
            <div class="list-item" onclick="openAssignment('${a.id}')" style="cursor: pointer;">
              <div class="list-item-content">
                <h4>${a.title}</h4>
                <p>${a.description || 'No description'}</p>
                <small style="color: var(--gray);">Due: ${a.due_at ? new Date(a.due_at).toLocaleString() : 'No due date'} | ${a.max_points} points</small>
              </div>
              ${a.submission ? `<span class="badge badge-${a.submission.status === 'graded' ? 'success' : a.submission.status === 'late' ? 'warning' : 'primary'}">${a.submission.status}</span>` : '<span class="badge badge-secondary">Not submitted</span>'}
            </div>
          `).join('')
        }
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadMeetings() {
  const content = document.getElementById('classroom-content');
  const isTeacher = currentUser.role !== 'student';
  
  try {
    const data = await api.getMeetings(currentClassroom);
    
    content.innerHTML = `
      ${isTeacher ? `
        <div style="display: flex; gap: 1rem; margin-bottom: 1rem;">
          <button class="btn btn-primary" onclick="showMeetingModal()">Schedule Meeting</button>
          <button class="btn btn-success" onclick="startInstantMeeting()">Start Instant Meeting</button>
        </div>
      ` : ''}
      <div class="card">
        ${data.meetings.length === 0 ? '<div class="empty-state">No meetings scheduled</div>' :
          data.meetings.map(m => `
            <div class="list-item">
              <div class="list-item-content">
                <h4>${m.title}</h4>
                <p>Start: ${new Date(m.start_at).toLocaleString()} | Duration: ${m.duration_minutes} min</p>
                <small style="color: var(--gray);">Attendance: ${m.attendance_count || 0}</small>
              </div>
              <button class="btn btn-primary btn-sm" onclick="joinMeeting('${m.id}', '${m.link}')">Join</button>
            </div>
          `).join('')
        }
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadMembers() {
  const content = document.getElementById('classroom-content');
  
  try {
    const data = await api.getClassroomMembers(currentClassroom);
    
    content.innerHTML = `
      <div class="card">
        ${data.members.map(m => `
          <div class="list-item">
            <div class="list-item-content">
              <h4>${m.name}</h4>
              <p>${m.email}</p>
            </div>
            <span class="badge badge-${m.role === 'teacher' ? 'primary' : 'secondary'}">${m.role}</span>
          </div>
        `).join('')}
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadClassroomAnalytics() {
  const content = document.getElementById('classroom-content');
  
  try {
    const data = await api.getClassroomAnalytics(currentClassroom);
    const analytics = data.analytics;
    
    content.innerHTML = `
      <div class="stats-grid">
        <div class="card stat-card">
          <div class="stat-value">${analytics.student_count}</div>
          <div class="stat-label">Students</div>
        </div>
        <div class="card stat-card">
          <div class="stat-value">${analytics.total_assignments}</div>
          <div class="stat-label">Assignments</div>
        </div>
        <div class="card stat-card">
          <div class="stat-value">${analytics.submissions.submitted + analytics.submissions.graded}</div>
          <div class="stat-label">Submissions</div>
        </div>
        <div class="card stat-card">
          <div class="stat-value">${analytics.submissions.late}</div>
          <div class="stat-label">Late Submissions</div>
        </div>
      </div>
      
      <div class="card">
        <h3 style="margin-bottom: 1rem;">Meeting Attendance</h3>
        ${analytics.meetings.length === 0 ? '<p>No meetings yet</p>' :
          analytics.meetings.map(m => `
            <div class="list-item">
              <div class="list-item-content">
                <h4>${m.title}</h4>
                <p>${new Date(m.start_at).toLocaleString()}</p>
              </div>
              <span class="badge badge-primary">${m.attendance_count} attendees</span>
            </div>
          `).join('')
        }
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function openAssignment(id) {
  try {
    const data = await api.getAssignment(id);
    const assignment = data.assignment;
    const isTeacher = currentUser.role !== 'student';
    
    let modalContent = `
      <h3>${assignment.title}</h3>
      <p style="margin: 1rem 0;">${assignment.description || 'No description'}</p>
      <p><strong>Due:</strong> ${assignment.due_at ? new Date(assignment.due_at).toLocaleString() : 'No due date'}</p>
      <p><strong>Max Points:</strong> ${assignment.max_points}</p>
    `;
    
    if (isTeacher && assignment.submissions) {
      modalContent += `
        <h4 style="margin-top: 1.5rem;">Submissions (${assignment.submissions.length})</h4>
        <div style="max-height: 300px; overflow-y: auto;">
          ${assignment.submissions.map(s => `
            <div class="list-item" style="padding: 0.5rem 0;">
              <div>
                <strong>${s.student_name}</strong>
                <span class="badge badge-${s.status === 'graded' ? 'success' : s.status === 'late' ? 'warning' : 'primary'}">${s.status}</span>
                ${s.score !== null ? `<span> - Score: ${s.score}/${assignment.max_points}</span>` : ''}
              </div>
              ${s.status !== 'graded' && s.status !== 'assigned' ? `
                <button class="btn btn-sm btn-primary" onclick="showGradeModal('${s.id}', ${assignment.max_points})">Grade</button>
              ` : ''}
            </div>
          `).join('')}
        </div>
      `;
    } else if (!isTeacher) {
      const submission = assignment.submission;
      if (submission && submission.status === 'graded') {
        modalContent += `
          <div style="margin-top: 1.5rem; padding: 1rem; background: rgba(16, 185, 129, 0.1); border-radius: 0.5rem;">
            <h4>Your Grade: ${submission.score}/${assignment.max_points}</h4>
            ${submission.feedback ? `<p style="margin-top: 0.5rem;">${submission.feedback}</p>` : ''}
          </div>
        `;
      } else {
        modalContent += `
          <div style="margin-top: 1.5rem;">
            <h4>Submit Assignment</h4>
            <p style="color: var(--gray); margin-bottom: 1rem;">Upload your work to submit this assignment.</p>
            <button class="btn btn-primary" onclick="submitAssignment('${id}')">Submit</button>
          </div>
        `;
      }
    }
    
    showModal('Assignment Details', modalContent);
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function submitAssignment(assignmentId) {
  try {
    await api.submitAssignment(assignmentId, { attachments: [] });
    showToast('Assignment submitted!', 'success');
    closeModal();
    loadAssignments();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function showGradeModal(submissionId, maxPoints) {
  const content = `
    <form onsubmit="handleGrade(event, '${submissionId}')">
      <div class="form-group">
        <label>Score (0-${maxPoints})</label>
        <input type="number" class="form-control" id="grade-score" min="0" max="${maxPoints}" required>
      </div>
      <div class="form-group">
        <label>Feedback (optional)</label>
        <textarea class="form-control" id="grade-feedback" rows="3"></textarea>
      </div>
      <button type="submit" class="btn btn-primary">Submit Grade</button>
    </form>
  `;
  showModal('Grade Submission', content);
}

async function handleGrade(e, submissionId) {
  e.preventDefault();
  const score = parseInt(document.getElementById('grade-score').value);
  const feedback = document.getElementById('grade-feedback').value;
  
  try {
    await api.gradeSubmission(submissionId, score, feedback);
    showToast('Grade submitted!', 'success');
    closeModal();
    loadAssignments();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function joinMeeting(meetingId, link) {
  try {
    await api.joinMeeting(meetingId);
    window.open(link, '_blank');
    showToast('Joining meeting...', 'success');
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function startInstantMeeting() {
  try {
    const classroomData = await api.getClassroom(currentClassroom);
    const data = await api.createMeeting({
      classroom_id: currentClassroom,
      title: `Instant Meeting - ${classroomData.classroom.title}`,
      is_instant: true
    });
    window.open(data.meeting.link, '_blank');
    showToast('Meeting started!', 'success');
    loadMeetings();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadNotifications() {
  const content = document.getElementById('main-content');
  
  try {
    const data = await api.getNotifications();
    
    content.innerHTML = `
      <div class="page-header">
        <h1>Notifications</h1>
        <button class="btn btn-secondary" onclick="markAllRead()">Mark All as Read</button>
      </div>
      <div class="card">
        ${data.notifications.length === 0 ? '<div class="empty-state">No notifications</div>' :
          data.notifications.map(n => `
            <div class="list-item" style="opacity: ${n.is_read ? 0.6 : 1};">
              <div class="list-item-content">
                <h4>${n.title}</h4>
                <p>${n.body || ''}</p>
                <small style="color: var(--gray);">${new Date(n.created_at).toLocaleString()}</small>
              </div>
              ${!n.is_read ? `<button class="btn btn-sm btn-secondary" onclick="markRead('${n.id}')">Mark Read</button>` : ''}
            </div>
          `).join('')
        }
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function markRead(id) {
  try {
    await api.markNotificationRead(id);
    loadNotifications();
    loadNotificationCount();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function markAllRead() {
  try {
    await api.markAllNotificationsRead();
    loadNotifications();
    loadNotificationCount();
    showToast('All notifications marked as read', 'success');
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function loadSettings() {
  const content = document.getElementById('main-content');
  
  content.innerHTML = `
    <div class="page-header">
      <h1>Settings</h1>
    </div>
    
    <div class="card">
      <h3 style="margin-bottom: 1rem;">Profile</h3>
      <form onsubmit="updateProfile(event)">
        <div class="form-group">
          <label>Name</label>
          <input type="text" class="form-control" id="settings-name" value="${currentUser.name}">
        </div>
        <div class="form-group">
          <label>Email</label>
          <input type="email" class="form-control" value="${currentUser.email}" disabled>
        </div>
        <button type="submit" class="btn btn-primary">Update Profile</button>
      </form>
    </div>
    
    <div class="card">
      <h3 style="margin-bottom: 1rem;">Preferences</h3>
      <div class="form-group">
        <label>Theme</label>
        <select class="form-control" id="settings-theme" onchange="updateTheme()">
          <option value="light" ${currentUser.theme === 'light' ? 'selected' : ''}>Light</option>
          <option value="dark" ${currentUser.theme === 'dark' ? 'selected' : ''}>Dark</option>
        </select>
      </div>
      <div class="form-group">
        <label>
          <input type="checkbox" id="settings-notifications" ${currentUser.notifications_enabled ? 'checked' : ''} onchange="updateNotificationPrefs()">
          Enable Notifications
        </label>
      </div>
    </div>
    
    <div class="card">
      <h3 style="margin-bottom: 1rem;">Change Password</h3>
      <form onsubmit="changePassword(event)">
        <div class="form-group">
          <label>Current Password</label>
          <input type="password" class="form-control" id="current-password" required>
        </div>
        <div class="form-group">
          <label>New Password</label>
          <input type="password" class="form-control" id="new-password" required>
        </div>
        <button type="submit" class="btn btn-primary">Change Password</button>
      </form>
    </div>
  `;
}

async function updateProfile(e) {
  e.preventDefault();
  const name = document.getElementById('settings-name').value;
  
  try {
    const data = await api.updateMe({ name });
    currentUser = data.user;
    localStorage.setItem('user', JSON.stringify(data.user));
    updateUserUI();
    showToast('Profile updated!', 'success');
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function updateTheme() {
  const theme = document.getElementById('settings-theme').value;
  
  try {
    const data = await api.updateMe({ theme });
    currentUser = data.user;
    localStorage.setItem('user', JSON.stringify(data.user));
    updateUserUI();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function updateNotificationPrefs() {
  const enabled = document.getElementById('settings-notifications').checked;
  
  try {
    const data = await api.updateMe({ notifications_enabled: enabled });
    currentUser = data.user;
    localStorage.setItem('user', JSON.stringify(data.user));
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function changePassword(e) {
  e.preventDefault();
  const currentPassword = document.getElementById('current-password').value;
  const newPassword = document.getElementById('new-password').value;
  
  try {
    await api.changePassword(currentPassword, newPassword);
    showToast('Password changed!', 'success');
    document.getElementById('current-password').value = '';
    document.getElementById('new-password').value = '';
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadAdmin() {
  if (currentUser.role !== 'admin') {
    showToast('Access denied', 'error');
    loadPage('classrooms');
    return;
  }
  
  const content = document.getElementById('main-content');
  
  try {
    const analyticsData = await api.getAnalytics();
    const analytics = analyticsData.analytics;
    
    content.innerHTML = `
      <div class="page-header">
        <h1>Admin Dashboard</h1>
      </div>
      
      <div class="stats-grid">
        <div class="card stat-card">
          <div class="stat-value">${analytics.total_users}</div>
          <div class="stat-label">Total Users</div>
        </div>
        <div class="card stat-card">
          <div class="stat-value">${analytics.active_classrooms}</div>
          <div class="stat-label">Active Classrooms</div>
        </div>
        <div class="card stat-card">
          <div class="stat-value">${analytics.total_assignments}</div>
          <div class="stat-label">Assignments</div>
        </div>
        <div class="card stat-card">
          <div class="stat-value">${analytics.total_meetings}</div>
          <div class="stat-label">Meetings</div>
        </div>
      </div>
      
      <div class="tabs">
        <div class="tab active" onclick="loadAdminUsers()">Users</div>
        <div class="tab" onclick="loadAdminClassrooms()">Classrooms</div>
      </div>
      
      <div id="admin-content"></div>
    `;
    
    loadAdminUsers();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadAdminUsers() {
  document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
  event.target.classList.add('active');
  
  const content = document.getElementById('admin-content');
  
  try {
    const data = await api.getUsers();
    
    content.innerHTML = `
      <div class="card">
        ${data.users.map(u => `
          <div class="list-item">
            <div class="list-item-content">
              <h4>${u.name}</h4>
              <p>${u.email}</p>
            </div>
            <div style="display: flex; gap: 0.5rem; align-items: center;">
              <span class="badge badge-${u.role === 'admin' ? 'danger' : u.role === 'teacher' ? 'primary' : 'secondary'}">${u.role}</span>
              <select class="form-control" style="width: auto;" onchange="updateUserRole('${u.id}', this.value)">
                <option value="student" ${u.role === 'student' ? 'selected' : ''}>Student</option>
                <option value="teacher" ${u.role === 'teacher' ? 'selected' : ''}>Teacher</option>
                <option value="admin" ${u.role === 'admin' ? 'selected' : ''}>Admin</option>
              </select>
              <button class="btn btn-sm ${u.is_active ? 'btn-danger' : 'btn-success'}" onclick="toggleUserActive('${u.id}', ${!u.is_active})">
                ${u.is_active ? 'Deactivate' : 'Activate'}
              </button>
            </div>
          </div>
        `).join('')}
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function loadAdminClassrooms() {
  document.querySelectorAll('.tab').forEach(t => t.classList.remove('active'));
  event.target.classList.add('active');
  
  const content = document.getElementById('admin-content');
  
  try {
    const data = await api.getAllClassrooms();
    
    content.innerHTML = `
      <div class="card">
        ${data.classrooms.map(c => `
          <div class="list-item">
            <div class="list-item-content">
              <h4>${c.title}</h4>
              <p>Owner: ${c.owner_name} | Members: ${c.member_count}</p>
            </div>
            <div style="display: flex; gap: 0.5rem;">
              <span class="badge badge-${c.is_archived ? 'secondary' : 'success'}">${c.is_archived ? 'Archived' : 'Active'}</span>
              <button class="btn btn-sm btn-danger" onclick="deleteClassroomAdmin('${c.id}')">Delete</button>
            </div>
          </div>
        `).join('')}
      </div>
    `;
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function updateUserRole(userId, role) {
  try {
    await api.updateUser(userId, { role });
    showToast('User role updated', 'success');
  } catch (error) {
    showToast(error.message, 'error');
    loadAdminUsers();
  }
}

async function toggleUserActive(userId, isActive) {
  try {
    await api.updateUser(userId, { is_active: isActive });
    showToast(`User ${isActive ? 'activated' : 'deactivated'}`, 'success');
    loadAdminUsers();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

async function deleteClassroomAdmin(classroomId) {
  if (!confirm('Are you sure you want to delete this classroom? This action cannot be undone.')) return;
  
  try {
    await api.deleteClassroom(classroomId);
    showToast('Classroom deleted', 'success');
    loadAdminClassrooms();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function showModal(title, content) {
  document.getElementById('modal-title').textContent = title;
  document.getElementById('modal-body').innerHTML = content;
  document.getElementById('modal-overlay').classList.add('show');
}

function closeModal() {
  document.getElementById('modal-overlay').classList.remove('show');
}

function showJoinModal() {
  const content = `
    <form onsubmit="handleJoinClassroom(event)">
      <div class="form-group">
        <label>Classroom Code</label>
        <input type="text" class="form-control" id="join-code" placeholder="Enter 6-character code" required>
      </div>
      <button type="submit" class="btn btn-primary">Join Classroom</button>
    </form>
  `;
  showModal('Join Classroom', content);
}

async function handleJoinClassroom(e) {
  e.preventDefault();
  const code = document.getElementById('join-code').value;
  
  try {
    await api.joinClassroom(code);
    showToast('Joined classroom!', 'success');
    closeModal();
    loadClassrooms();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function showCreateClassroomModal() {
  const content = `
    <form onsubmit="handleCreateClassroom(event)">
      <div class="form-group">
        <label>Title</label>
        <input type="text" class="form-control" id="classroom-title" required>
      </div>
      <div class="form-group">
        <label>Description</label>
        <textarea class="form-control" id="classroom-description" rows="3"></textarea>
      </div>
      <div class="form-group">
        <label>Start Date</label>
        <input type="date" class="form-control" id="classroom-start">
      </div>
      <div class="form-group">
        <label>End Date</label>
        <input type="date" class="form-control" id="classroom-end">
      </div>
      <button type="submit" class="btn btn-primary">Create Classroom</button>
    </form>
  `;
  showModal('Create Classroom', content);
}

async function handleCreateClassroom(e) {
  e.preventDefault();
  
  const data = {
    title: document.getElementById('classroom-title').value,
    description: document.getElementById('classroom-description').value,
    start_date: document.getElementById('classroom-start').value || null,
    end_date: document.getElementById('classroom-end').value || null
  };
  
  try {
    await api.createClassroom(data);
    showToast('Classroom created!', 'success');
    closeModal();
    loadClassrooms();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function showAnnouncementModal() {
  const content = `
    <form onsubmit="handleCreateAnnouncement(event)">
      <div class="form-group">
        <label>Title</label>
        <input type="text" class="form-control" id="announcement-title" required>
      </div>
      <div class="form-group">
        <label>Content</label>
        <textarea class="form-control" id="announcement-body" rows="4"></textarea>
      </div>
      <button type="submit" class="btn btn-primary">Post Announcement</button>
    </form>
  `;
  showModal('Post Announcement', content);
}

async function handleCreateAnnouncement(e) {
  e.preventDefault();
  
  const data = {
    title: document.getElementById('announcement-title').value,
    body: document.getElementById('announcement-body').value
  };
  
  try {
    await api.createAnnouncement(currentClassroom, data);
    showToast('Announcement posted!', 'success');
    closeModal();
    loadAnnouncements();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function showAssignmentModal() {
  const content = `
    <form onsubmit="handleCreateAssignment(event)">
      <div class="form-group">
        <label>Title</label>
        <input type="text" class="form-control" id="assignment-title" required>
      </div>
      <div class="form-group">
        <label>Description</label>
        <textarea class="form-control" id="assignment-description" rows="3"></textarea>
      </div>
      <div class="form-group">
        <label>Due Date</label>
        <input type="datetime-local" class="form-control" id="assignment-due">
      </div>
      <div class="form-group">
        <label>Max Points</label>
        <input type="number" class="form-control" id="assignment-points" value="100">
      </div>
      <button type="submit" class="btn btn-primary">Create Assignment</button>
    </form>
  `;
  showModal('Create Assignment', content);
}

async function handleCreateAssignment(e) {
  e.preventDefault();
  
  const data = {
    classroom_id: currentClassroom,
    title: document.getElementById('assignment-title').value,
    description: document.getElementById('assignment-description').value,
    due_at: document.getElementById('assignment-due').value || null,
    max_points: parseInt(document.getElementById('assignment-points').value) || 100
  };
  
  try {
    await api.createAssignment(data);
    showToast('Assignment created!', 'success');
    closeModal();
    loadAssignments();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function showMeetingModal() {
  const content = `
    <form onsubmit="handleCreateMeeting(event)">
      <div class="form-group">
        <label>Title</label>
        <input type="text" class="form-control" id="meeting-title" required>
      </div>
      <div class="form-group">
        <label>Start Time</label>
        <input type="datetime-local" class="form-control" id="meeting-start" required>
      </div>
      <div class="form-group">
        <label>Duration (minutes)</label>
        <input type="number" class="form-control" id="meeting-duration" value="60">
      </div>
      <button type="submit" class="btn btn-primary">Schedule Meeting</button>
    </form>
  `;
  showModal('Schedule Meeting', content);
}

async function handleCreateMeeting(e) {
  e.preventDefault();
  
  const data = {
    classroom_id: currentClassroom,
    title: document.getElementById('meeting-title').value,
    start_at: document.getElementById('meeting-start').value,
    duration_minutes: parseInt(document.getElementById('meeting-duration').value) || 60
  };
  
  try {
    await api.createMeeting(data);
    showToast('Meeting scheduled!', 'success');
    closeModal();
    loadMeetings();
  } catch (error) {
    showToast(error.message, 'error');
  }
}

function toggleDropdown() {
  document.getElementById('user-dropdown').classList.toggle('show');
}

function showToast(message, type = 'info') {
  const toast = document.getElementById('toast');
  toast.textContent = message;
  toast.className = `toast ${type}`;
  toast.classList.add('show');
  
  setTimeout(() => {
    toast.classList.remove('show');
  }, 3000);
}

document.addEventListener('click', (e) => {
  if (!e.target.closest('.user-menu')) {
    document.getElementById('user-dropdown').classList.remove('show');
  }
});

document.addEventListener('DOMContentLoaded', init);
