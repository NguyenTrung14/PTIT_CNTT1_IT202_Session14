drop database if exists ss14_ex2;
create database ss14_ex2;
use ss14_ex2;

create table users(
	user_id int primary key auto_increment,
    username varchar(50) not null,
    posts_count int default(0)
)engine=InnoDB;

create table posts(
	post_id int auto_increment not null,
    user_id int not null,
    content text not null,
    created_at datetime default(current_timestamp()),
    likes_count int default(0),
    primary key(post_id, user_id),
    foreign key (user_id) references users(user_id)
    on update cascade
    on delete cascade
)engine=InnoDB;

create table likes(
	like_id int auto_increment not null,
    post_id int not null,
    user_id int not null,
    primary key (like_id, post_id, user_id),
    foreign key (user_id) references users(user_id)
    on update cascade
    on delete cascade,
    foreign key (post_id) references posts(post_id)
    on update cascade
    on delete cascade
)engine=InnoDB;

insert into users(username, posts_count)
values ('alice', 0), 
('bob', 0);

select * from users;
select * from posts;

start transaction;
insert into posts(user_id, content)
values (1, 'Bài viết đầu tiên của alice');

update users set posts_count = posts_count + 1 where user_id = 1;
commit;

select * from users;
select * from posts;

start transaction;
insert into posts(user_id, content)
values (999, 'Bài viết sẽ fail để test rollback');

update users set posts_count = posts_count + 1 where user_id = 999;
rollback;

select * from users;
select * from posts;

insert into posts(user_id, content)
values (1, 'Bài viết đầu tiên của alice');

start transaction;
insert into likes(post_id, user_id)
values (1, 2);

update posts set like_count = like_count + 1 where post_id = 1;
commit;
select * from likes where post_id = 1 and user_id = 2;
select post_id, like_count from posts where post_id = 1;

start transaction;
insert into likes(post_id, user_id)
values (1, 2);

update posts set like_count = like_count + 1 where post_id = 1;
commit;

rollback;
select * from likes where post_id = 1 and user_id = 2;
select post_id, like_count from posts where post_id = 1;

