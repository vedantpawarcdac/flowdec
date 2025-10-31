CREATE VIEW user_productivity_summary AS
    SELECT 
        u.id as user_id,
        u.name,
        u.email,
        u.department_id,
        d.name as department_name,
        COUNT(DISTINCT ta.task_id) as total_assigned_tasks,
        COUNT(DISTINCT CASE WHEN t.status = 'done' THEN t.id END) as completed_tasks,
        ROUND(
            CAST(COUNT(DISTINCT CASE WHEN t.status = 'done' THEN t.id END) AS FLOAT) / 
            NULLIF(COUNT(DISTINCT ta.task_id), 0) * 100, 
            2
        ) as completion_percentage,
        COALESCE(SUM(t.actual_hours), 0) as total_hours_worked,
        COUNT(DISTINCT CASE WHEN t.due_date < CURRENT_TIMESTAMP AND t.status != 'done' THEN t.id END) as overdue_tasks
    FROM users u
    LEFT JOIN departments d ON u.department_id = d.id
    LEFT JOIN task_assignees ta ON u.id = ta.user_id
    LEFT JOIN tasks t ON ta.task_id = t.id
    WHERE u.is_active = 1
    GROUP BY u.id, u.name, u.email, u.department_id, d.name
/* user_productivity_summary(user_id,name,email,department_id,department_name,total_assigned_tasks,completed_tasks,completion_percentage,total_hours_worked,overdue_tasks) */;
CREATE VIEW department_efficiency AS
    SELECT 
        d.id as department_id,
        d.name as department_name,
        d.organisation_id,
        COUNT(DISTINCT u.id) as total_users,
        COUNT(DISTINCT t.id) as total_tasks,
        COUNT(DISTINCT CASE WHEN t.status = 'done' THEN t.id END) as completed_tasks,
        COUNT(DISTINCT CASE WHEN t.status = 'in_progress' THEN t.id END) as in_progress_tasks,
        COUNT(DISTINCT CASE WHEN t.status = 'todo' THEN t.id END) as pending_tasks,
        ROUND(
            CAST(COUNT(DISTINCT CASE WHEN t.status = 'done' THEN t.id END) AS FLOAT) / 
            NULLIF(COUNT(DISTINCT t.id), 0) * 100,
            2
        ) as completion_rate,
        COALESCE(AVG(t.actual_hours), 0) as avg_task_hours
    FROM departments d
    LEFT JOIN users u ON d.id = u.department_id AND u.is_active = 1
    LEFT JOIN tasks t ON d.id = t.department_id
    WHERE d.is_active = 1
    GROUP BY d.id, d.name, d.organisation_id
/* department_efficiency(department_id,department_name,organisation_id,total_users,total_tasks,completed_tasks,in_progress_tasks,pending_tasks,completion_rate,avg_task_hours) */;
CREATE VIEW task_overview AS
    SELECT 
        t.id,
        t.title,
        t.status,
        t.priority,
        t.due_date,
        t.created_at,
        t.department_id,
        d.name as department_name,
        creator.name as created_by_name,
        creator.email as created_by_email,
        GROUP_CONCAT(assignee.name, ', ') as assignees,
        COUNT(DISTINCT tc.id) as comment_count,
        COUNT(DISTINCT ta.id) as attachment_count,
        CASE 
            WHEN t.due_date < CURRENT_TIMESTAMP AND t.status != 'done' THEN 1 
            ELSE 0 
        END as is_overdue
    FROM tasks t
    LEFT JOIN departments d ON t.department_id = d.id
    LEFT JOIN users creator ON t.created_by_id = creator.id
    LEFT JOIN task_assignees tas ON t.id = tas.task_id
    LEFT JOIN users assignee ON tas.user_id = assignee.id
    LEFT JOIN task_comments tc ON t.id = tc.task_id
    LEFT JOIN task_attachments ta ON t.id = ta.task_id
    GROUP BY t.id, t.title, t.status, t.priority, t.due_date, t.created_at, 
             t.department_id, d.name, creator.name, creator.email
/* task_overview(id,title,status,priority,due_date,created_at,department_id,department_name,created_by_name,created_by_email,assignees,comment_count,attachment_count,is_overdue) */;
CREATE VIEW recent_activity AS
    SELECT 
        'task_created' as activity_type,
        t.id as entity_id,
        t.title as activity_title,
        t.created_at as activity_time,
        u.name as user_name,
        t.department_id
    FROM tasks t
    JOIN users u ON t.created_by_id = u.id
    UNION ALL
    SELECT 
        'task_completed' as activity_type,
        t.id as entity_id,
        t.title as activity_title,
        t.completed_date as activity_time,
        u.name as user_name,
        t.department_id
    FROM tasks t
    JOIN users u ON t.created_by_id = u.id
    WHERE t.status = 'done' AND t.completed_date IS NOT NULL
    ORDER BY activity_time DESC
    LIMIT 100
/* recent_activity(activity_type,entity_id,activity_title,activity_time,user_name,department_id) */;
CREATE TABLE organisations (
	id INTEGER NOT NULL, 
	name VARCHAR(200) NOT NULL, 
	email VARCHAR(120) NOT NULL, 
	contact VARCHAR(20), 
	logo VARCHAR(255), 
	color_palette VARCHAR(50), 
	theme VARCHAR(20), 
	created_at DATETIME, 
	updated_at DATETIME, 
	is_active BOOLEAN, 
	PRIMARY KEY (id), 
	UNIQUE (name), 
	UNIQUE (email)
);
CREATE TABLE roles (
	id INTEGER NOT NULL, 
	name VARCHAR(50) NOT NULL, 
	description VARCHAR(255), 
	permissions TEXT, 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	UNIQUE (name)
);
CREATE TABLE tags (
	id INTEGER NOT NULL, 
	name VARCHAR(50) NOT NULL, 
	color VARCHAR(7), 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	UNIQUE (name)
);
CREATE TABLE email_templates (
	id INTEGER NOT NULL, 
	name VARCHAR(100) NOT NULL, 
	subject VARCHAR(255) NOT NULL, 
	body_html TEXT NOT NULL, 
	body_text TEXT, 
	variables TEXT, 
	description VARCHAR(255), 
	is_active BOOLEAN, 
	created_at DATETIME, 
	updated_at DATETIME, 
	PRIMARY KEY (id), 
	UNIQUE (name)
);
CREATE TABLE departments (
	id INTEGER NOT NULL, 
	name VARCHAR(100) NOT NULL, 
	description TEXT, 
	organisation_id INTEGER NOT NULL, 
	created_at DATETIME, 
	is_active BOOLEAN, 
	PRIMARY KEY (id), 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE
);
CREATE TABLE holidays (
	id INTEGER NOT NULL, 
	name VARCHAR(200) NOT NULL, 
	description TEXT, 
	date DATE NOT NULL, 
	holiday_type VARCHAR(50), 
	country VARCHAR(50), 
	organisation_id INTEGER, 
	is_active BOOLEAN, 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE
);
CREATE INDEX ix_holidays_date ON holidays (date);
CREATE TABLE system_settings (
	id INTEGER NOT NULL, 
	organisation_id INTEGER, 
	setting_key VARCHAR(100) NOT NULL, 
	setting_value TEXT, 
	setting_type VARCHAR(20), 
	description VARCHAR(255), 
	is_public BOOLEAN, 
	created_at DATETIME, 
	updated_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE
);
CREATE TABLE users (
	id INTEGER NOT NULL, 
	email VARCHAR(120) NOT NULL, 
	password_hash VARCHAR(255) NOT NULL, 
	name VARCHAR(100) NOT NULL, 
	phone VARCHAR(20), 
	designation VARCHAR(100), 
	profile_picture VARCHAR(255), 
	bio TEXT, 
	linkedin VARCHAR(255), 
	twitter VARCHAR(255), 
	github VARCHAR(255), 
	organisation_id INTEGER NOT NULL, 
	department_id INTEGER, 
	is_active BOOLEAN, 
	is_email_verified BOOLEAN, 
	email_verification_token VARCHAR(100), 
	last_login DATETIME, 
	created_at DATETIME, 
	updated_at DATETIME, 
	theme_preference VARCHAR(20), 
	notification_enabled BOOLEAN, 
	email_notification_enabled BOOLEAN, date_of_birth DATE, annual_leave_quota INTEGER DEFAULT 0, sick_leave_quota INTEGER DEFAULT 0, personal_leave_quota INTEGER DEFAULT 0, leave_quota_set_by_id INTEGER, 
	PRIMARY KEY (id), 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE, 
	FOREIGN KEY(department_id) REFERENCES departments (id) ON DELETE SET NULL
);
CREATE UNIQUE INDEX ix_users_email ON users (email);
CREATE TABLE user_roles (
	user_id INTEGER NOT NULL, 
	role_id INTEGER NOT NULL, 
	PRIMARY KEY (user_id, role_id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(role_id) REFERENCES roles (id) ON DELETE CASCADE
);
CREATE TABLE user_tags (
	user_id INTEGER NOT NULL, 
	tag_id INTEGER NOT NULL, 
	PRIMARY KEY (user_id, tag_id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(tag_id) REFERENCES tags (id) ON DELETE CASCADE
);
CREATE TABLE tasks (
	id INTEGER NOT NULL, 
	title VARCHAR(200) NOT NULL, 
	description TEXT, 
	status VARCHAR(20), 
	priority VARCHAR(20), 
	due_date DATETIME, 
	start_date DATETIME, 
	completed_date DATETIME, 
	created_at DATETIME, 
	updated_at DATETIME, 
	estimated_hours FLOAT, 
	actual_hours FLOAT, 
	created_by_id INTEGER, 
	department_id INTEGER, 
	board_column VARCHAR(20), 
	board_position INTEGER, 
	is_ai_generated BOOLEAN, 
	ai_metadata TEXT, 
	deliverables TEXT, 
	PRIMARY KEY (id), 
	FOREIGN KEY(created_by_id) REFERENCES users (id) ON DELETE SET NULL, 
	FOREIGN KEY(department_id) REFERENCES departments (id) ON DELETE SET NULL
);
CREATE TABLE chat_channels (
	id INTEGER NOT NULL, 
	name VARCHAR(100) NOT NULL, 
	description TEXT, 
	channel_type VARCHAR(20), 
	department_id INTEGER, 
	organisation_id INTEGER NOT NULL, 
	is_private BOOLEAN, 
	created_by_id INTEGER, 
	created_at DATETIME, 
	is_active BOOLEAN, 
	PRIMARY KEY (id), 
	FOREIGN KEY(department_id) REFERENCES departments (id) ON DELETE CASCADE, 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE, 
	FOREIGN KEY(created_by_id) REFERENCES users (id) ON DELETE SET NULL
);
CREATE TABLE online_status (
	id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	is_online BOOLEAN, 
	last_seen DATETIME, 
	socket_id VARCHAR(100), 
	PRIMARY KEY (id), 
	UNIQUE (user_id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE analytics_reports (
	id INTEGER NOT NULL, 
	organisation_id INTEGER NOT NULL, 
	report_type VARCHAR(50) NOT NULL, 
	report_period_start DATETIME NOT NULL, 
	report_period_end DATETIME NOT NULL, 
	metrics TEXT NOT NULL, 
	tasks_created INTEGER, 
	tasks_completed INTEGER, 
	completion_rate FLOAT, 
	average_task_time FLOAT, 
	department_id INTEGER, 
	user_id INTEGER, 
	is_generated BOOLEAN, 
	generated_at DATETIME, 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE, 
	FOREIGN KEY(department_id) REFERENCES departments (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE leave_requests (
	id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	leave_type VARCHAR(50) NOT NULL, 
	start_date DATE NOT NULL, 
	end_date DATE NOT NULL, 
	total_days INTEGER NOT NULL, 
	reason TEXT NOT NULL, 
	supporting_document VARCHAR(500), 
	status VARCHAR(20), 
	approved_by_id INTEGER, 
	approval_notes TEXT, 
	approved_at DATETIME, 
	requested_at DATETIME, 
	updated_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(approved_by_id) REFERENCES users (id) ON DELETE SET NULL
);
CREATE TABLE audit_logs (
	id INTEGER NOT NULL, 
	user_id INTEGER, 
	organisation_id INTEGER, 
	action VARCHAR(100) NOT NULL, 
	entity_type VARCHAR(50), 
	entity_id INTEGER, 
	old_value TEXT, 
	new_value TEXT, 
	ip_address VARCHAR(50), 
	user_agent VARCHAR(255), 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE SET NULL, 
	FOREIGN KEY(organisation_id) REFERENCES organisations (id) ON DELETE CASCADE
);
CREATE INDEX ix_audit_logs_created_at ON audit_logs (created_at);
CREATE TABLE task_tags (
	task_id INTEGER NOT NULL, 
	tag_id INTEGER NOT NULL, 
	PRIMARY KEY (task_id, tag_id), 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(tag_id) REFERENCES tags (id) ON DELETE CASCADE
);
CREATE TABLE task_assignees (
	task_id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	PRIMARY KEY (task_id, user_id), 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE task_comments (
	id INTEGER NOT NULL, 
	content TEXT NOT NULL, 
	task_id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	parent_id INTEGER, 
	created_at DATETIME, 
	updated_at DATETIME, 
	is_edited BOOLEAN, 
	PRIMARY KEY (id), 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(parent_id) REFERENCES task_comments (id) ON DELETE CASCADE
);
CREATE TABLE task_attachments (
	id INTEGER NOT NULL, 
	filename VARCHAR(255) NOT NULL, 
	original_filename VARCHAR(255) NOT NULL, 
	file_path VARCHAR(500) NOT NULL, 
	file_size INTEGER, 
	mime_type VARCHAR(100), 
	task_id INTEGER NOT NULL, 
	uploaded_by_id INTEGER, 
	uploaded_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(uploaded_by_id) REFERENCES users (id) ON DELETE SET NULL
);
CREATE TABLE time_logs (
	id INTEGER NOT NULL, 
	task_id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	start_time DATETIME NOT NULL, 
	end_time DATETIME, 
	duration FLOAT, 
	notes TEXT, 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE task_history (
	id INTEGER NOT NULL, 
	task_id INTEGER NOT NULL, 
	user_id INTEGER, 
	action VARCHAR(50) NOT NULL, 
	old_value TEXT, 
	new_value TEXT, 
	field_changed VARCHAR(50), 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE SET NULL
);
CREATE TABLE messages (
	id INTEGER NOT NULL, 
	content TEXT NOT NULL, 
	sender_id INTEGER NOT NULL, 
	recipient_id INTEGER, 
	channel_id INTEGER, 
	message_type VARCHAR(20), 
	attachment_path VARCHAR(500), 
	attachment_filename VARCHAR(255), 
	task_card_id INTEGER, 
	is_read BOOLEAN, 
	read_at DATETIME, 
	is_edited BOOLEAN, 
	is_deleted BOOLEAN, 
	created_at DATETIME, 
	updated_at DATETIME, is_delivered BOOLEAN DEFAULT 0, delivered_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(sender_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(recipient_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(channel_id) REFERENCES chat_channels (id) ON DELETE CASCADE, 
	FOREIGN KEY(task_card_id) REFERENCES tasks (id) ON DELETE SET NULL
);
CREATE INDEX ix_messages_created_at ON messages (created_at);
CREATE TABLE channel_members (
	channel_id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	joined_at DATETIME, 
	PRIMARY KEY (channel_id, user_id), 
	FOREIGN KEY(channel_id) REFERENCES chat_channels (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE typing_indicators (
	id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	channel_id INTEGER, 
	recipient_id INTEGER, 
	is_typing BOOLEAN, 
	updated_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(channel_id) REFERENCES chat_channels (id) ON DELETE CASCADE, 
	FOREIGN KEY(recipient_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE notifications (
	id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	title VARCHAR(200) NOT NULL, 
	message TEXT NOT NULL, 
	notification_type VARCHAR(50), 
	task_id INTEGER, 
	message_id INTEGER, 
	action_url VARCHAR(500), 
	is_read BOOLEAN, 
	read_at DATETIME, 
	created_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE, 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE CASCADE, 
	FOREIGN KEY(message_id) REFERENCES messages (id) ON DELETE CASCADE
);
CREATE INDEX ix_notifications_created_at ON notifications (created_at);
CREATE TRIGGER update_analytics_on_task_completion
    AFTER UPDATE OF status ON tasks
    WHEN NEW.status = 'done' AND OLD.status != 'done'
    BEGIN
        -- This trigger fires when a task is marked as done
        UPDATE tasks SET completed_date = CURRENT_TIMESTAMP WHERE id = NEW.id;
    END;
CREATE TRIGGER log_user_creation
    AFTER INSERT ON users
    BEGIN
        INSERT INTO audit_logs (
            user_id, organisation_id, action, entity_type, entity_id, 
            new_value, created_at
        ) VALUES (
            NEW.id, NEW.organisation_id, 'user_created', 'User', NEW.id,
            'User created: ' || NEW.email, CURRENT_TIMESTAMP
        );
    END;
CREATE TRIGGER update_task_timestamp
    AFTER UPDATE ON tasks
    BEGIN
        UPDATE tasks SET updated_at = CURRENT_TIMESTAMP WHERE id = NEW.id;
    END;
CREATE TRIGGER update_task_hours_on_time_log
    AFTER INSERT ON time_logs
    BEGIN
        UPDATE tasks 
        SET actual_hours = (
            SELECT COALESCE(SUM(duration), 0) 
            FROM time_logs 
            WHERE task_id = NEW.task_id
        )
        WHERE id = NEW.task_id;
    END;
CREATE TRIGGER notify_task_assignment
    AFTER INSERT ON task_assignees
    BEGIN
        INSERT INTO notifications (
            user_id, title, message, notification_type, task_id, 
            action_url, created_at
        )
        SELECT 
            NEW.user_id,
            'New Task Assigned',
            'You have been assigned to: ' || t.title,
            'task_assigned',
            NEW.task_id,
            '/tasks/' || NEW.task_id,
            CURRENT_TIMESTAMP
        FROM tasks t WHERE t.id = NEW.task_id;
    END;
CREATE INDEX idx_tasks_status ON tasks(status);
CREATE INDEX idx_tasks_priority ON tasks(priority);
CREATE INDEX idx_tasks_due_date ON tasks(due_date);
CREATE INDEX idx_tasks_department ON tasks(department_id);
CREATE INDEX idx_messages_created_at ON messages(created_at);
CREATE INDEX idx_messages_sender ON messages(sender_id);
CREATE INDEX idx_messages_recipient ON messages(recipient_id);
CREATE INDEX idx_notifications_user ON notifications(user_id, is_read);
CREATE INDEX idx_audit_logs_created ON audit_logs(created_at);
CREATE INDEX idx_users_organisation ON users(organisation_id);
CREATE INDEX idx_users_department ON users(department_id);
CREATE TABLE meetings (
	id INTEGER NOT NULL, 
	title VARCHAR(200) NOT NULL, 
	description TEXT, 
	meeting_type VARCHAR(50), 
	location VARCHAR(200), 
	meeting_link VARCHAR(500), 
	start_time DATETIME NOT NULL, 
	end_time DATETIME NOT NULL, 
	timezone VARCHAR(50), 
	status VARCHAR(20), 
	is_recurring BOOLEAN, 
	recurrence_pattern VARCHAR(50), 
	recurrence_end_date DATETIME, 
	reminder_minutes INTEGER, 
	send_email_reminder BOOLEAN, 
	priority VARCHAR(20), 
	is_private BOOLEAN, 
	department_id INTEGER, 
	task_id INTEGER, 
	organizer_id INTEGER NOT NULL, 
	created_at DATETIME, 
	updated_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(department_id) REFERENCES departments (id) ON DELETE SET NULL, 
	FOREIGN KEY(task_id) REFERENCES tasks (id) ON DELETE SET NULL, 
	FOREIGN KEY(organizer_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE meeting_attendees (
	meeting_id INTEGER NOT NULL, 
	user_id INTEGER NOT NULL, 
	status VARCHAR(20), 
	responded_at DATETIME, 
	PRIMARY KEY (meeting_id, user_id), 
	FOREIGN KEY(meeting_id) REFERENCES meetings (id) ON DELETE CASCADE, 
	FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE
);
CREATE TABLE meeting_agenda (
	id INTEGER NOT NULL, 
	meeting_id INTEGER NOT NULL, 
	title VARCHAR(200) NOT NULL, 
	description TEXT, 
	duration_minutes INTEGER, 
	"order" INTEGER, 
	is_completed BOOLEAN, 
	PRIMARY KEY (id), 
	FOREIGN KEY(meeting_id) REFERENCES meetings (id) ON DELETE CASCADE
);
CREATE TABLE meeting_notes (
	id INTEGER NOT NULL, 
	meeting_id INTEGER NOT NULL, 
	content TEXT NOT NULL, 
	note_type VARCHAR(50), 
	created_by_id INTEGER, 
	created_at DATETIME, 
	updated_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(meeting_id) REFERENCES meetings (id) ON DELETE CASCADE, 
	FOREIGN KEY(created_by_id) REFERENCES users (id) ON DELETE SET NULL
);
CREATE TABLE meeting_attachments (
	id INTEGER NOT NULL, 
	meeting_id INTEGER NOT NULL, 
	filename VARCHAR(255) NOT NULL, 
	original_filename VARCHAR(255) NOT NULL, 
	file_path VARCHAR(500) NOT NULL, 
	file_size INTEGER, 
	mime_type VARCHAR(100), 
	uploaded_by_id INTEGER, 
	uploaded_at DATETIME, 
	PRIMARY KEY (id), 
	FOREIGN KEY(meeting_id) REFERENCES meetings (id) ON DELETE CASCADE, 
	FOREIGN KEY(uploaded_by_id) REFERENCES users (id) ON DELETE SET NULL
);
