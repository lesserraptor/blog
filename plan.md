this folder is my personal blog. it uses jekyll to assemble the blog, and then when i git push to github, it uses github actions to render it and publish to neocities.com.  the repo is here: https://github.com/lesserraptor/blog

separately, i have a bookmark program that uses a firefox extension to push new bookmarks to a github repo, which then uses github actions to publish them to a github page. here's the repo: https://github.com/lesserraptor/bookmarks, and here's the page it publishes: https://lesserraptor.github.io/bookmarks/

i also publish links to youtube videos in the _data/music.yml file. that turns into a list of youtube videos using the song_list.md template in this directory.

links are stored as data in _data/links


what i want to build:

i think i want to start posting all links and all songs as individual data files instead of stack in a single data file. that way they can have their own metadata and can re-sort in different pages more easily. also, the song page is getting unweildy, and it would be better if it broke it up like it does posts.

i need a page for each of these:
- guitar players
- android apps
- pc
- websites
- bookmarks
- music


each of those pages should list a post per each link that is currently listed there. these posts should have tags on them to make them easily identified as something that needs to be added to those category pages. 

adding a new category page should be easy; there should be a list of pages and what tags would be required for a post to show on that page.

bookmarks should come from the bookmarks repo.

once a day, a job should grab all the bookmarks that were posted for the day and aggregate them together into a "links" blog post. that post wouldn't show on the bookmarks page, but it would show on the blog.

music posts should be posted to the blog like normal OR come in through a bookmark with "music" tag.

on the main page, i just want the left side categories to become links to the relevant category pages.
