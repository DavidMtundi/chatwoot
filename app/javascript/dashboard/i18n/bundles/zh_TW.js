const files = import.meta.glob('../locale/zh_TW/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
