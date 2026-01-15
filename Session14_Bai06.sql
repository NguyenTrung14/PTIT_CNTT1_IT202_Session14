drop database if exists ss14_ex6;
create database ss14_ex6;
use ss14_ex6;

create table users(
	user_id int primary key auto_increment,
	username varchar(50) not null,
	posts_count int default 0,
	following_count int default 0,
	followers_count int default 0
) engine=innodb;

create table posts(
	post_id int auto_increment not null,
	user_id int not null,
	content text not null,
	created_at datetime default current_timestamp(),
	likes_count int default 0,
	comments_count int default 0,
	primary key(post_id, user_id),
	foreign key (user_id) references users(user_id)
		on update cascade
		on delete cascade
) engine=innodb;

create table likes(
	like_id int auto_increment not null,
	post_id int not null,
	user_id int not null,
	primary key (like_id, post_id, user_id),
	unique (post_id, user_id),
	foreign key (user_id) references users(user_id)
		on update cascade
		on delete cascade,
	foreign key (post_id) references posts(post_id)
		on update cascade
		on delete cascade
) engine=innodb;

create table followers(
	follower_id int not null,
	followed_id int not null,
	primary key (follower_id, followed_id),
	foreign key (follower_id) references users(user_id)
		on update cascade
		on delete cascade,
	foreign key (followed_id) references users(user_id)
		on update cascade
		on delete cascade
) engine=innodb;

create table follow_log (
	log_id int auto_increment primary key,
	follower_id int,
	followed_id int,
	error_message varchar(255) not null,
	logged_at datetime default current_timestamp()
) engine=innodb;

create table comments(
	comment_id int auto_increment,
	post_id int not null,
	user_id int not null,
	content text not null,
	created_at datetime default current_timestamp(),
	primary key(comment_id, post_id, user_id),
	foreign key (user_id) references users(user_id)
		on update cascade
		on delete cascade,
	foreign key (post_id) references posts(post_id)
		on update cascade
		on delete cascade
) engine=innodb;

create table delete_log (
	log_id int auto_increment primary key,
	post_id int not null,
	deleted_by int not null,
	deleted_at datetime default current_timestamp()
) engine=innodb;

alter table users
add column friends_count int default 0;

drop table if exists friends;
drop table if exists friend_requests;

create table friend_requests (
	request_id int primary key auto_increment,
	from_user_id int not null,
	to_user_id int not null,
	status enum('pending','accepted','rejected') default 'pending',
	created_at datetime default current_timestamp(),
	foreign key (from_user_id) references users(user_id)
		on update cascade on delete cascade,
	foreign key (to_user_id) references users(user_id)
		on update cascade on delete cascade
) engine=innodb;

create table friends (
	user_id int not null,
	friend_id int not null,
	primary key (user_id, friend_id),
	foreign key (user_id) references users(user_id)
		on update cascade on delete cascade,
	foreign key (friend_id) references users(user_id)
		on update cascade on delete cascade
) engine=innodb;

insert into users(username) values ('alice'), ('bob');

start transaction;
insert into posts(user_id, content) values (1, 'bai viet dau tien cua alice');
update users set posts_count = posts_count + 1 where user_id = 1;
commit;

delimiter $$

drop procedure if exists sp_follow_user $$
create procedure sp_follow_user(in p_follower_id int, in p_followed_id int)
sp: begin
	declare v_exists_follower int default 0;
	declare v_exists_followed int default 0;
	declare v_already_followed int default 0;
	declare v_err varchar(255);

	declare exit handler for sqlexception
	begin
		rollback;
		insert into follow_log(follower_id, followed_id, error_message)
		values (p_follower_id, p_followed_id, 'sql exception');
	end;

	start transaction;

	select count(*) into v_exists_follower from users where user_id = p_follower_id;
	select count(*) into v_exists_followed from users where user_id = p_followed_id;

	if v_exists_follower = 0 or v_exists_followed = 0 then
		set v_err = 'user not found';
		insert into follow_log(follower_id, followed_id, error_message)
		values (p_follower_id, p_followed_id, v_err);
		rollback;
		leave sp;
	end if;

	if p_follower_id = p_followed_id then
		set v_err = 'cannot follow yourself';
		insert into follow_log(follower_id, followed_id, error_message)
		values (p_follower_id, p_followed_id, v_err);
		rollback;
		leave sp;
	end if;

	select count(*) into v_already_followed
	from followers
	where follower_id = p_follower_id and followed_id = p_followed_id;

	if v_already_followed > 0 then
		set v_err = 'already followed';
		insert into follow_log(follower_id, followed_id, error_message)
		values (p_follower_id, p_followed_id, v_err);
		rollback;
		leave sp;
	end if;

	insert into followers(follower_id, followed_id)
	values (p_follower_id, p_followed_id);

	update users set following_count = following_count + 1 where user_id = p_follower_id;
	update users set followers_count = followers_count + 1 where user_id = p_followed_id;

	commit;
end $$

drop procedure if exists sp_post_comment $$
create procedure sp_post_comment(in p_post_id int, in p_user_id int, in p_content text)
begin
	declare exit handler for sqlexception
	begin
		rollback;
	end;

	start transaction;

	insert into comments(post_id, user_id, content)
	values (p_post_id, p_user_id, p_content);

	update posts set comments_count = comments_count + 1 where post_id = p_post_id;

	commit;
end $$

drop procedure if exists sp_delete_post $$
create procedure sp_delete_post(in p_post_id int, in p_user_id int)
sp: begin
	declare v_owner_id int default null;

	declare continue handler for not found set v_owner_id = null;

	declare exit handler for sqlexception
	begin
		rollback;
	end;

	start transaction;

	select user_id into v_owner_id
	from posts
	where post_id = p_post_id
	limit 1
	for update;

	if v_owner_id is null or v_owner_id <> p_user_id then
		rollback;
		leave sp;
	end if;

	delete from likes where post_id = p_post_id;
	delete from comments where post_id = p_post_id;
	delete from posts where post_id = p_post_id;

	update users
	set posts_count = case when posts_count > 0 then posts_count - 1 else 0 end
	where user_id = p_user_id;

	insert into delete_log(post_id, deleted_by)
	values (p_post_id, p_user_id);

	commit;
end $$

drop procedure if exists sp_accept_friend_request $$
create procedure sp_accept_friend_request(in p_request_id int, in p_to_user_id int)
proc: begin
	declare v_from_id int default null;
	declare v_to_id int default null;
	declare v_status varchar(20) default null;
	declare v_is_friend int default 0;

	declare continue handler for not found set v_from_id = null;

	declare exit handler for sqlexception
	begin
		rollback;
	end;

	set transaction isolation level repeatable read;
	start transaction;

	select from_user_id, to_user_id, status
	into v_from_id, v_to_id, v_status
	from friend_requests
	where request_id = p_request_id
	for update;

	if v_from_id is null or v_to_id <> p_to_user_id or v_status <> 'pending' then
		rollback;
		leave proc;
	end if;

	select count(*) into v_is_friend
	from friends
	where user_id = v_from_id and friend_id = v_to_id;

	if v_is_friend > 0 then
		rollback;
		leave proc;
	end if;

	insert into friends(user_id, friend_id) values (v_from_id, v_to_id);
	insert into friends(user_id, friend_id) values (v_to_id, v_from_id);

	update users
	set friends_count = friends_count + 1
	where user_id in (v_from_id, v_to_id);

	update friend_requests set status = 'accepted' where request_id = p_request_id;

	commit;
end $$

delimiter ;

call sp_follow_user(2, 1);
call sp_follow_user(2, 1);
call sp_follow_user(1, 1);
call sp_follow_user(999, 1);

call sp_post_comment(1, 2, 'comment thanh cong');

insert into likes(post_id, user_id) values (1, 2);
update posts set likes_count = likes_count + 1 where post_id = 1;

call sp_delete_post(1, 1);

insert into posts(user_id, content) values (1, 'post moi de test xoa khong hop le');
update users set posts_count = posts_count + 1 where user_id = 1;

call sp_delete_post(2, 2);

insert into friend_requests(from_user_id, to_user_id) values (1, 2);
set @rid = last_insert_id();

call sp_accept_friend_request(@rid, 2);
call sp_accept_friend_request(@rid, 2);

select * from posts;
select * from likes;
select * from comments order by created_at desc;
select * from users order by user_id;
select * from followers;
select * from follow_log order by logged_at desc;
select * from delete_log order by deleted_at desc;
select * from friend_requests order by request_id desc;
select * from friends order by user_id, friend_id;
