---
layout: post
title: "using this blog as bookmark repo"
tags: internet, blog
---
the other day, i posted about my [bookmark app](https://github.com/lesserraptor/bookmarks) i recently created. i've also recently been reading a lot about "the [indie web](https://indieweb.org/)".

put those two things together, and i realized that when google reader died back in the day, i "lost" the indie web. back then, i was subscribed to tons of RSS feeds in google reader, i would read them and save and comment all in one place. i had friends doing the same thing, and we'd cross-post. i also used to take the links from my feed and aggregate them into daily posts to my blog. all of that evaporated almost overnight, and there was so much excitement about delicious, facebook, google plus, google wave, etc that i don't think i fully grasped the magnitude of what i had lost.

the thing that was fun about the internet back then was exploring it and sharing it with others. not having some algorithm driving, and definitely not about losing control of the content that you were publishing. but all of that disappeared. i'm sure that google would have ruined reader anyway, so i'm not necessarily lamenting its loss, more the spirit of what it embodied back then.

so, to deal with this, i'm transforming this blog. it's going back to being a repository for my links in addition to being a repository for posts like this. i'm using AI to help me do a lot of the programming for this, but that just means i'm making it actually happen instead of coming up with a big plan, stumbling on a technical detail, and then quietly losing momentum. 

here's what i've got this site doing now:
- i can save bookmarks from my bookmarks app to github. once they are there, they show up on this site in "bookmarks".
- if i bookmark a youtube video and add the "music" tag to it, it turns into one of the "music" posts.
- if i bookmark a recipe and add the "recipe" tag, it ends up in "recipes".
- you can subscribe to my Atom feed of bookmarks here.
- once a day, around 3am, the blog will round up all the bookmarks and make a new blog post with all of them in it.

the processing for all of this is happening as github actions. everything is published to [neocities](https://neocities.org) as static content, but thanks to github actions i can do quite a lot of dynamic processing of data.

i've also signed this blog up for [webmentions.io](https://webmention.io/), and enabled all of that functionality across the site. i don't expect anything in the near future, but as i start to link to things, maybe i'll get the webmention comments back to me. that whole process was a bit more difficult to set up than i think anyone wants, but it is definitely a missing piece here. i don't want to outsource comments/social stuff to the social media platforms, they are surveillance systems and i'm just not interested.
