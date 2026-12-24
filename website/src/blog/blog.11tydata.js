export default {
  tags: "post",
  layout: "layouts/post.njk",
  date: "2026-12-24",
  isPost: true,
  permalink: "/blog/{{ page.fileSlug }}/",
  eleventyComputed: {
    pageName: (data) => data.heading,
    crumbs: (data) => [{ name: "Home", url: "/" }, { name: "Blog", url: "/blog/" }, { name: data.heading, url: data.page?.url }],
  },
};
