const API_BASE = '/api';

class ApiClient {
  constructor() {
    this.token = localStorage.getItem('token');
  }

  setToken(token) {
    this.token = token;
    if (token) {
      localStorage.setItem('token', token);
    } else {
      localStorage.removeItem('token');
    }
  }

  async request(endpoint, options = {}) {
    const url = `${API_BASE}${endpoint}`;
    const headers = {
      'Content-Type': 'application/json',
      ...options.headers
    };

    if (this.token) {
      headers['Authorization'] = `Bearer ${this.token}`;
    }

    try {
      const response = await fetch(url, {
        ...options,
        headers
      });

      const data = await response.json();

      if (!response.ok) {
        throw new Error(data.error || 'Request failed');
      }

      return data;
    } catch (error) {
      console.error('API Error:', error);
      throw error;
    }
  }

  async register(name, email, password, role = 'student') {
    const data = await this.request('/auth/register', {
      method: 'POST',
      body: JSON.stringify({ name, email, password, role })
    });
    this.setToken(data.access_token);
    return data;
  }

  async login(email, password) {
    const data = await this.request('/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email, password })
    });
    this.setToken(data.access_token);
    return data;
  }

  logout() {
    this.setToken(null);
    localStorage.removeItem('user');
    window.location.href = '/';
  }

  async getMe() {
    return this.request('/auth/me');
  }

  async updateMe(data) {
    return this.request('/auth/me', {
      method: 'PUT',
      body: JSON.stringify(data)
    });
  }

  async changePassword(currentPassword, newPassword) {
    return this.request('/auth/change-password', {
      method: 'POST',
      body: JSON.stringify({ current_password: currentPassword, new_password: newPassword })
    });
  }

  async getClassrooms() {
    return this.request('/classrooms');
  }

  async getClassroom(id) {
    return this.request(`/classrooms/${id}`);
  }

  async createClassroom(data) {
    return this.request('/classrooms', {
      method: 'POST',
      body: JSON.stringify(data)
    });
  }

  async updateClassroom(id, data) {
    return this.request(`/classrooms/${id}`, {
      method: 'PUT',
      body: JSON.stringify(data)
    });
  }

  async deleteClassroom(id) {
    return this.request(`/classrooms/${id}`, {
      method: 'DELETE'
    });
  }

  async joinClassroom(code) {
    return this.request('/classrooms/join', {
      method: 'POST',
      body: JSON.stringify({ code })
    });
  }

  async getClassroomMembers(classroomId) {
    return this.request(`/classrooms/${classroomId}/members`);
  }

  async getAnnouncements(classroomId) {
    return this.request(`/classrooms/${classroomId}/announcements`);
  }

  async createAnnouncement(classroomId, data) {
    return this.request(`/classrooms/${classroomId}/announcements`, {
      method: 'POST',
      body: JSON.stringify(data)
    });
  }

  async getAssignments(classroomId) {
    return this.request(`/assignments/classroom/${classroomId}`);
  }

  async getAssignment(id) {
    return this.request(`/assignments/${id}`);
  }

  async createAssignment(data) {
    return this.request('/assignments', {
      method: 'POST',
      body: JSON.stringify(data)
    });
  }

  async updateAssignment(id, data) {
    return this.request(`/assignments/${id}`, {
      method: 'PUT',
      body: JSON.stringify(data)
    });
  }

  async deleteAssignment(id) {
    return this.request(`/assignments/${id}`, {
      method: 'DELETE'
    });
  }

  async submitAssignment(assignmentId, data) {
    return this.request(`/assignments/${assignmentId}/submit`, {
      method: 'POST',
      body: JSON.stringify(data)
    });
  }

  async gradeSubmission(submissionId, score, feedback) {
    return this.request(`/assignments/submissions/${submissionId}/grade`, {
      method: 'POST',
      body: JSON.stringify({ score, feedback })
    });
  }

  async getMeetings(classroomId) {
    return this.request(`/meetings/classroom/${classroomId}`);
  }

  async getMeeting(id) {
    return this.request(`/meetings/${id}`);
  }

  async createMeeting(data) {
    return this.request('/meetings', {
      method: 'POST',
      body: JSON.stringify(data)
    });
  }

  async updateMeeting(id, data) {
    return this.request(`/meetings/${id}`, {
      method: 'PUT',
      body: JSON.stringify(data)
    });
  }

  async deleteMeeting(id) {
    return this.request(`/meetings/${id}`, {
      method: 'DELETE'
    });
  }

  async joinMeeting(id) {
    return this.request(`/meetings/${id}/join`, {
      method: 'POST'
    });
  }

  async leaveMeeting(id) {
    return this.request(`/meetings/${id}/leave`, {
      method: 'POST'
    });
  }

  async getNotifications(unreadOnly = false) {
    return this.request(`/notifications?unread_only=${unreadOnly}`);
  }

  async markNotificationRead(id) {
    return this.request(`/notifications/${id}/read`, {
      method: 'POST'
    });
  }

  async markAllNotificationsRead() {
    return this.request('/notifications/read-all', {
      method: 'POST'
    });
  }

  async getUnreadCount() {
    return this.request('/notifications/unread-count');
  }

  async getUsers(role = null, active = null) {
    let query = '';
    if (role) query += `role=${role}&`;
    if (active !== null) query += `active=${active}`;
    return this.request(`/admin/users${query ? '?' + query : ''}`);
  }

  async updateUser(id, data) {
    return this.request(`/admin/users/${id}`, {
      method: 'PUT',
      body: JSON.stringify(data)
    });
  }

  async deleteUser(id) {
    return this.request(`/admin/users/${id}`, {
      method: 'DELETE'
    });
  }

  async getAllClassrooms() {
    return this.request('/admin/classrooms');
  }

  async getAnalytics() {
    return this.request('/admin/analytics');
  }

  async getClassroomAnalytics(classroomId) {
    return this.request(`/admin/analytics/classroom/${classroomId}`);
  }
}

const api = new ApiClient();
