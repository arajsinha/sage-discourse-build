export default function () {
  this.route("sageExperts", { path: "/experts" }, function () {
    this.route("tag", { path: "/:tag_name" });
  });
}
