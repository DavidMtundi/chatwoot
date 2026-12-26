const files = import.meta.glob('../locale/ko/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
